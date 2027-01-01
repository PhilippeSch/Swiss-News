import Foundation
import Combine

@MainActor
class RSSFeedParser: ObservableObject {
    /// Everything the feeds delivered, by category. Views want `items(for:)`,
    /// which applies the time filter.
    @Published private(set) var newsItems: [String: [NewsItem]] = [:]
    /// The articles of all active categories in one list, newest first.
    @Published private(set) var headlines: [Headline] = []
    @Published private(set) var state: LoadingState = .idle
    @Published private(set) var loadingCategories: Set<String> = []
    /// Categories whose last fetch failed. Their previous articles stay listed.
    @Published private(set) var failedCategories: Set<String> = []
    /// True when the last fetch reached no publisher at all. Stays true during
    /// automatic checks, until a server answers.
    @Published private(set) var isOffline = false
    let settings: Settings

    private var refreshTask: Task<Void, Never>?
    private var settingsObservers: Set<AnyCancellable> = []
    private var fetchedCategoryIds: Set<String>?
    private let urlSession: URLSession
    private let cache: NewsCacheStore?
    private let prefetcher: ArticlePrefetcher?
    private let connectionTimeout: TimeInterval
    private var lastConnectionCheck: Date?

    /// - Parameter prefetcher: saves article texts once the feeds are in. Nil
    ///   leaves offline reading off.
    init(
        settings: Settings,
        urlSession: URLSession? = nil,
        cache: NewsCacheStore? = NewsCacheStore(),
        prefetcher: ArticlePrefetcher? = nil,
        connectionTimeout: TimeInterval = Constants.Network.connectionTimeout
    ) {
        self.settings = settings
        self.urlSession = urlSession ?? AppURLSession.default
        self.cache = cache
        self.prefetcher = prefetcher
        self.connectionTimeout = connectionTimeout
        observeSettings()
    }

    private func observeSettings() {
        // Published properties emit before they are set, hence the hop to the
        // next main queue turn. Filtering happens locally, without a fetch.
        settings.$cutoffHours
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateHeadlines() }
            .store(in: &settingsObservers)

        settings.$savesArticlesOffline
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.saveArticlesOffline() }
            .store(in: &settingsObservers)
    }

    // MARK: - Reading

    /// The articles to show for a category: those inside the time filter, or
    /// the latest few when a quiet category has none.
    func items(for categoryId: String) -> [NewsItem] {
        let items = newsItems[categoryId] ?? []
        let recent = Self.filter(items, cutoffHours: settings.cutoffHours)
        guard recent.isEmpty else { return recent }
        return Array(items.sorted { $0.pubDate > $1.pubDate }.prefix(Constants.Feed.quietCategoryItemCount))
    }

    private static func filter(_ items: [NewsItem], cutoffHours: Double) -> [NewsItem] {
        guard cutoffHours > 0 else { return items }
        let cutoffDate = Date().addingTimeInterval(-cutoffHours * 3600)
        return items.filter { $0.pubDate > cutoffDate }
    }

    private func updateHeadlines() {
        let categories = settings.activeCategories.map { category in
            (sourceId: category.sourceId,
             items: Self.filter(newsItems[category.id] ?? [], cutoffHours: settings.cutoffHours))
        }
        let merged = Headline.merged(categories, limit: Constants.Feed.maxHeadlines)
        if merged != headlines {
            headlines = merged
        }
    }

    // MARK: - Loading

    /// Restores the last persisted articles so the first frame has content.
    /// Does nothing once a fetch has already produced results.
    func loadCachedContent() async {
        guard case .idle = state, let cache else { return }
        guard let snapshot = await cache.load(), !snapshot.itemsByCategory.isEmpty else { return }
        guard case .idle = state else { return }

        newsItems = snapshot.itemsByCategory
        state = .loaded(snapshot.savedAt)
        updateHeadlines()
    }

    /// How many feeds may be in flight at once. Enough to hide latency without
    /// opening a socket per category.
    static let maxConcurrentFetches = 8

    /// The merged list is rebuilt at most this often while feeds arrive.
    private static let headlineUpdateInterval: TimeInterval = 0.5

    private struct FeedResult: Sendable {
        let categoryId: String
        let items: [NewsItem]?
        let error: AppError?
        /// Whether a server answered, if only with an error.
        var didAnswer = true
        /// Whether the watch itself reports that it has no network.
        var isWithoutNetwork = false
    }

    private enum FetchEvent: Sendable {
        case feed(FeedResult)
        case connectionTimeout
    }

    /// - Parameter force: bypasses the freshness check. Pull-to-refresh and an
    ///   explicit retry always fetch; a wrist-raise does not.
    func fetchAllFeeds(force: Bool = false) async {
        if !force {
            if let refreshTask {
                await refreshTask.value
                return
            }
            if !isOffline, let lastUpdate = state.lastUpdate, !isMissingCategories,
               Date().timeIntervalSince(lastUpdate) < Constants.Network.cacheValidityDuration {
                fetchedCategoryIds = Set(settings.activeCategories.map(\.id))
                // Nothing to refresh, so carry on where saving was interrupted.
                if prefetcher?.isSaving != true {
                    saveArticlesOffline()
                }
                return
            }
        }

        // Without a connection, an automatic check is nothing to look at.
        await startFetch(isVisible: force || !isOffline)
    }

    /// Finds out whether the connection is gone, or back again. For views whose
    /// own request got no answer.
    func checkConnection() async {
        guard refreshTask == nil else { return }
        if !isOffline, let lastConnectionCheck,
           Date().timeIntervalSince(lastConnectionCheck) < Constants.Network.connectionCheckInterval {
            return
        }
        await startFetch(isVisible: false)
    }

    private func startFetch(isVisible: Bool) async {
        // The newest request wins: it knows the current selection. Running it
        // in a task of its own keeps it alive when the calling view goes away.
        let previous = refreshTask
        previous?.cancel()
        let task = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            await performFetch(isVisible: isVisible)
        }
        refreshTask = task
        await task.value
        if refreshTask == task {
            refreshTask = nil
        }
    }

    /// Fetches again if other categories are selected than were last fetched.
    func refreshIfSelectionChanged() async {
        guard Set(settings.activeCategories.map(\.id)) != fetchedCategoryIds else { return }
        await fetchAllFeeds(force: true)
    }

    private var isMissingCategories: Bool {
        settings.activeCategories.contains { newsItems[$0.id] == nil && !failedCategories.contains($0.id) }
    }

    /// The first category of every source, then the second of every source, and
    /// so on. One publisher that is down must not look like a lost connection.
    private static func alternatingSources(_ categories: [NewsCategory]) -> [NewsCategory] {
        var countBySource: [String: Int] = [:]
        let ranked = categories.enumerated().map { index, category in
            let rank = countBySource[category.sourceId, default: 0]
            countBySource[category.sourceId] = rank + 1
            return (rank: rank, index: index, category: category)
        }
        return ranked.sorted { ($0.rank, $0.index) < ($1.rank, $1.index) }.map(\.category)
    }

    /// - Parameter isVisible: whether to show that the feeds are being updated
    ///   before any server has answered.
    private func performFetch(isVisible: Bool) async {
        let categories = Self.alternatingSources(settings.activeCategories)
        let categoryIds = Set(categories.map(\.id))
        let lastUpdate = state.lastUpdate

        // Headlines first: nothing else may compete for the connection.
        prefetcher?.cancel()
        lastConnectionCheck = Date()
        fetchedCategoryIds = categoryIds
        newsItems = newsItems.filter { categoryIds.contains($0.key) }
        failedCategories.formIntersection(categoryIds)
        let stateBefore = state
        if isVisible {
            state = .loading(lastUpdate: lastUpdate)
        }
        loadingCategories = []
        updateHeadlines()

        guard !categories.isEmpty else {
            state = .loaded(lastUpdate ?? Date())
            return
        }

        let session = urlSession
        var errorsByCategory: [String: AppError] = [:]
        var lastHeadlineUpdate = Date()
        var openCategories = categoryIds
        let connectionTimeout = connectionTimeout
        // The feeds themselves show whether there is a connection. The status
        // the system reports can be fine while nothing gets through.
        var hasAnswer = false
        var hasLostConnection = false
        var unansweredInARow = 0

        // Bounded concurrency: start a window of fetches, then top it up as each
        // one lands, so total time approaches the slowest feed rather than the sum.
        await withTaskGroup(of: FetchEvent.self) { group in
            var pending = categories.makeIterator()

            for _ in 0..<Self.maxConcurrentFetches {
                guard let category = pending.next() else { break }
                group.addTask { .feed(await Self.loadFeed(for: category, using: session)) }
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(connectionTimeout))
                return .connectionTimeout
            }

            // This loop runs on the main actor, so results are applied as they
            // arrive and each category's spinner clears independently.
            while !openCategories.isEmpty, let event = await group.next() {
                guard !Task.isCancelled else { break }
                guard case .feed(let result) = event else {
                    if hasAnswer { continue }
                    hasLostConnection = true
                    break
                }
                if result.didAnswer {
                    unansweredInARow = 0
                    if !hasAnswer {
                        hasAnswer = true
                        isOffline = false
                        state = .loading(lastUpdate: lastUpdate)
                        loadingCategories = openCategories
                    }
                } else {
                    unansweredInARow += 1
                    // The second part covers a connection that breaks off halfway.
                    if result.isWithoutNetwork
                        || (hasAnswer && unansweredInARow >= Self.maxConcurrentFetches) {
                        hasLostConnection = true
                        break
                    }
                }
                openCategories.remove(result.categoryId)
                if let items = result.items {
                    if newsItems[result.categoryId] != items {
                        newsItems[result.categoryId] = items
                    }
                    failedCategories.remove(result.categoryId)
                } else if let error = result.error {
                    errorsByCategory[result.categoryId] = error
                    failedCategories.insert(result.categoryId)
                }
                loadingCategories.remove(result.categoryId)

                if Date().timeIntervalSince(lastHeadlineUpdate) > Self.headlineUpdateInterval {
                    updateHeadlines()
                    lastHeadlineUpdate = Date()
                }

                if let category = pending.next() {
                    group.addTask { .feed(await Self.loadFeed(for: category, using: session)) }
                }
            }
            group.cancelAll()
        }

        // A newer fetch has taken over and reports the outcome.
        guard !Task.isCancelled else {
            loadingCategories = []
            state = lastUpdate.map(LoadingState.loaded) ?? .idle
            return
        }

        updateHeadlines()
        loadingCategories = []

        guard hasAnswer else {
            // Nothing got through. What is listed stays, with the time it is from.
            isOffline = true
            failedCategories = []
            if !newsItems.isEmpty {
                state = .loaded(lastUpdate ?? Date())
            } else if isVisible {
                state = .error(errorsByCategory.values.first
                    ?? .networkError(URLError(.notConnectedToInternet).localizedDescription))
            } else {
                state = stateBefore
            }
            return
        }

        isOffline = hasLostConnection
        failedCategories.formUnion(openCategories)

        // One dead feed is marked on its row. Only a complete failure concerns
        // the whole app, and with saved articles to read it is no error either.
        let allFailed = failedCategories.isSuperset(of: categoryIds)
        if !allFailed {
            state = .loaded(Date())
        } else if newsItems.isEmpty, let error = categories.lazy.compactMap({ errorsByCategory[$0.id] }).first {
            state = .error(error)
        } else {
            state = .loaded(lastUpdate ?? Date())
        }

        if !allFailed {
            await persistCache()
            if !hasLostConnection {
                saveArticlesOffline()
            }
        }
    }

    /// Queues the article texts, newest first, now that the headlines are in.
    private func saveArticlesOffline() {
        guard let prefetcher else { return }
        guard settings.savesArticlesOffline else {
            prefetcher.start(links: [], keeping: [])
            return
        }

        var seen: Set<String> = []
        let shown = settings.activeCategories
            .flatMap { items(for: $0.id) }
            .sorted { $0.pubDate > $1.pubDate }
            .map(\.link)
            .filter { seen.insert($0).inserted }
        prefetcher.start(
            links: Array(shown.prefix(Constants.Feed.maxOfflineArticles)),
            keeping: newsItems.values.flatMap { $0.map(\.link) }
        )
    }

    private func persistCache() async {
        guard let cache, !newsItems.isEmpty else { return }
        await cache.save(itemsByCategory: newsItems, savedAt: state.lastUpdate ?? Date())
    }

    /// Fetches and parses one feed. `nonisolated` on purpose: the network wait
    /// and the XML parse must stay off the main actor.
    private nonisolated static func loadFeed(
        for category: NewsCategory,
        using session: URLSession
    ) async -> FeedResult {
        do {
            let items = try await fetchNews(from: category.feedURL, using: session)
            return FeedResult(categoryId: category.id, items: items, error: nil)
        } catch let error as AppError {
            // Skip 406 errors (Not Acceptable) - server doesn't serve this feed
            if error == .serverError(406) {
                return FeedResult(categoryId: category.id, items: [], error: nil)
            }
            let didAnswer = if case .networkError = error { false } else { true }
            return FeedResult(categoryId: category.id, items: nil, error: error, didAnswer: didAnswer)
        } catch {
            return FeedResult(
                categoryId: category.id, items: nil, error: .networkError(error.localizedDescription),
                didAnswer: false, isWithoutNetwork: (error as? URLError)?.isWithoutNetwork ?? false
            )
        }
    }

    private nonisolated static func fetchNews(
        from urlString: String,
        using session: URLSession
    ) async throws -> [NewsItem] {
        guard let url = URL(string: urlString) else {
            throw AppError.invalidURL(urlString)
        }

        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (watchOS) SwissNewsApp/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("application/rss+xml, application/xml, text/xml, */*", forHTTPHeaderField: "Accept")
        request.timeoutInterval = Constants.Network.timeoutInterval

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.networkError("Invalid response")
        }

        guard httpResponse.statusCode == 200 else {
            throw AppError.serverError(httpResponse.statusCode)
        }

        let parser = XMLParser(data: data)
        let delegate = RSSParserDelegate()
        parser.delegate = delegate

        guard parser.parse() else {
            if let error = parser.parserError {
                throw AppError.parsingError(error.localizedDescription)
            }
            throw AppError.parsingError("Unknown parsing error")
        }

        let items = delegate.newsItems

        // If no items were parsed, that's an error
        if items.isEmpty {
            throw AppError.noData
        }

        // Some feeds list the same article twice, which lists cannot show.
        var seen: Set<String> = []
        return Array(items.filter { seen.insert($0.id).inserted }.prefix(Constants.Feed.maxItemsPerCategory))
    }

    func reset() {
        refreshTask?.cancel()
        refreshTask = nil
        fetchedCategoryIds = nil
        newsItems.removeAll()
        headlines.removeAll()
        failedCategories.removeAll()
        loadingCategories.removeAll()
        isOffline = false
        lastConnectionCheck = nil
        state = .idle
        prefetcher?.start(links: [], keeping: [])

        if let cache {
            Task { await cache.clear() }
        }
    }

    func resetState() {
        state = .idle
    }

    #if DEBUG
    /// Lets tests check again without waiting.
    func forgetLastConnectionCheck() {
        lastConnectionCheck = nil
    }
    #endif
}
