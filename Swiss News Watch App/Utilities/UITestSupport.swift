#if DEBUG
import Foundation

/// Puts the app into a known state for UI tests: no welcome screen, a fixed
/// category selection, and canned feeds instead of the live network.
///
/// Debug-only, and inert unless the launch arguments ask for it, so it cannot
/// affect a release build or a normal debug run.
enum UITestSupport {
    static let launchArgument = "-UITesting"
    /// Starts at the welcome screen instead of the seeded feed.
    static let firstLaunchArgument = "-UITestingFirstLaunch"

    /// On its own: keeps the saved articles as if they were two hours old, but
    /// no request gets an answer, like on a watch with Wi-Fi switched on and
    /// nothing in reach.
    static let noConnectionArgument = "-SimulateNoConnection"

    static var hasNoConnection: Bool {
        ProcessInfo.processInfo.arguments.contains(noConnectionArgument)
    }

    static let unansweredSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [UnansweredProtocol.self]
        return URLSession(configuration: configuration)
    }()

    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(launchArgument)
    }

    /// Categories the tests expect on the home screen, in this order.
    static let categoryIds = [
        "srf_news_all",
        "srf_news_swiss",
        "srf_news_international",
        "srf_news_economy",
        "srf_sport_all",
        "srf_culture_all",
        "srf_knowledge_all"
    ]

    static func prepare() {
        if hasNoConnection {
            ageSavedArticles()
        }
        guard isActive else { return }

        let defaults = UserDefaults.standard
        let isFirstLaunch = ProcessInfo.processInfo.arguments.contains(firstLaunchArgument)
        defaults.set(isFirstLaunch, forKey: Constants.UserDefaults.firstLaunchKey)
        defaults.set(true, forKey: Constants.UserDefaults.selectedCategoriesInitializedKey)
        defaults.set(48.0, forKey: Constants.UserDefaults.cutoffHoursKey)
        defaults.removeObject(forKey: Constants.UserDefaults.readArticlesKey)

        if let categories = try? JSONEncoder().encode(Set(categoryIds)) {
            defaults.set(categories, forKey: Constants.UserDefaults.selectedCategoriesKey)
        }
        if let sources = try? JSONEncoder().encode(Set(["srf"])) {
            defaults.set(sources, forKey: Constants.UserDefaults.selectedSourcesKey)
        }

        if isFirstLaunch {
            defaults.removeObject(forKey: Constants.UserDefaults.selectedCategoriesKey)
            defaults.removeObject(forKey: Constants.UserDefaults.selectedSourcesKey)
        }

        // Start from an empty cache so the first screen is always a fresh fetch.
        let cache = NewsCacheStore()
        Task { await cache.clear() }
    }

    /// Blocks until done, so the app never sees the original time.
    private static func ageSavedArticles() {
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            let cache = NewsCacheStore()
            if let snapshot = await cache.load() {
                await cache.save(
                    itemsByCategory: snapshot.itemsByCategory, savedAt: Date().addingTimeInterval(-2 * 3600)
                )
            }
            done.signal()
        }
        done.wait()
    }

    /// A session serving canned feeds, so UI tests never depend on the network.
    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [UITestFeedProtocol.self]
        return URLSession(configuration: configuration)
    }

    /// Number of articles each stubbed category returns.
    static let articlesPerCategory = 4
    /// This feed carries one more article, 30 hours old, for the time filter.
    static let feedWithOlderArticle = "1890"
}

/// Never answers.
final class UnansweredProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {}
    override func stopLoading() {}
}

/// Answers every request with a small deterministic feed, or a 1x1 JPEG for
/// image URLs.
final class UITestFeedProtocol: URLProtocol {
    private static let rfc822: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        return formatter
    }()

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        let body = Self.body(for: url)
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: nil)!

        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func body(for url: URL) -> Data {
        guard !url.absoluteString.contains("/uitest-image") else {
            return jpegPixel
        }

        // Article pages, which ArticleView scrapes with SwiftSoup.
        if url.host == "test.local" {
            return """
            <html><body><article>
                <p>Erster Absatz des Testartikels für die UI-Tests.</p>
                <p>Zweiter Absatz mit weiterem Inhalt.</p>
            </article></body></html>
            """.data(using: .utf8)!
        }

        // Name articles after the feed so each category is distinguishable.
        let slug = url.lastPathComponent
        let hasOlderArticle = slug == UITestSupport.feedWithOlderArticle
        let count = UITestSupport.articlesPerCategory + (hasOlderArticle ? 1 : 0)
        let items = (1...count).map { index in
            let age: TimeInterval = index > UITestSupport.articlesPerCategory ? 30 * 3600 : Double(index) * 600
            return """
            <item>
                <title>Testartikel \(slug) Nummer \(index)</title>
                <description>Zusammenfassung des Testartikels \(index) aus Feed \(slug).</description>
                <pubDate>\(rfc822.string(from: Date().addingTimeInterval(-age)))</pubDate>
                <link>https://test.local/\(slug)/\(index)</link>
                <guid>uitest-\(slug)-\(index)</guid>
                <enclosure url="https://test.local/uitest-image/\(slug)-\(index).jpg" type="image/jpeg"/>
            </item>
            """
        }.joined(separator: "\n")

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/">
            <channel>
        \(items)
            </channel>
        </rss>
        """.data(using: .utf8)!
    }

    /// Smallest valid JPEG, so image rows resolve without a network hop.
    private static let jpegPixel: Data = Data(base64Encoded: """
    /9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0a\
    HBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAA\
    AAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AKp//2Q==
    """.replacingOccurrences(of: "\\\n", with: ""))!
}
#endif
