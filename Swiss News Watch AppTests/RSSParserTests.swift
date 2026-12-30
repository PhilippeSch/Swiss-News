import XCTest
import Combine
@testable import Swiss_News_Watch_App

@MainActor
final class RSSParserTests: XCTestCase {
    var parser: RSSFeedParser!
    var settings: Settings!
    
    private var cancellables: Set<AnyCancellable> = []

    @MainActor
    override func setUp() async throws {
        try await super.setUp()
        StubURLProtocol.reset()
        StubURLProtocol.responder = { _ in (200, FeedFixture.feed()) }
        settings = Settings()
        // Exactly one feed, so assertions are about the parser and not the
        // user's persisted category selection.
        settings.selectedSources = ["srf"]
        settings.selectedCategories = ["srf_news_all"]
        parser = RSSFeedParser(settings: settings, urlSession: StubURLProtocol.makeSession())
    }

    @MainActor
    override func tearDown() async throws {
        cancellables.removeAll()
        StubURLProtocol.reset()
        parser = nil
        settings = nil
        try await super.tearDown()
    }

    // MARK: - Loading state

    func testFetchAllFeedsMovesThroughLoadingToLoaded() async throws {
        XCTAssertEqual(parser.state, .idle, "Initial state should be idle")

        // Record every state the UI would observe, rather than sampling after a
        // sleep — sampling races with how fast the fetch completes.
        let recorder = StateRecorder()
        parser.$state
            .sink { recorder.append($0) }
            .store(in: &cancellables)

        await parser.fetchAllFeeds()

        XCTAssertEqual(recorder.states.first, .idle)
        XCTAssertTrue(
            recorder.states.contains(.loading(lastUpdate: nil)),
            "Should publish a loading state during the fetch, got \(recorder.states)"
        )
        XCTAssertNotNil(parser.state.lastUpdate, "Should finish with a timestamp")
        XCTAssertNil(parser.state.error, "Should finish without error")
    }

    func testFetchAllFeedsPopulatesSelectedCategory() async throws {
        await parser.fetchAllFeeds()

        XCTAssertEqual(parser.newsItems["srf_news_all"]?.count, 2)
        XCTAssertEqual(parser.newsItems["srf_news_all"]?.first?.title, "Artikel 1")
        XCTAssertTrue(parser.loadingCategories.isEmpty, "Loading spinners should clear")
    }

    func testFetchAllFeedsRequestsOnlySelectedCategories() async throws {
        await parser.fetchAllFeeds()

        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1)
        XCTAssertEqual(
            StubURLProtocol.requestedURLs.first?.absoluteString,
            "https://www.srf.ch/news/bnf/rss/1646"
        )
    }

    // MARK: - Throttling and persistence

    func testSecondFetchWithinValidityWindowIsSkipped() async throws {
        await parser.fetchAllFeeds()
        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1)

        // Simulates a wrist-raise moments later.
        await parser.fetchAllFeeds()

        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1, "Should not refetch inside the validity window")
    }

    func testForcedFetchBypassesTheThrottle() async throws {
        await parser.fetchAllFeeds()
        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1)

        // Pull-to-refresh.
        await parser.fetchAllFeeds(force: true)

        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 2, "Pull-to-refresh must always fetch")
    }

    func testCreatingTheParserDoesNotTriggerAFetch() async throws {
        // Longer than the debounce on the time filter observer.
        try await Task.sleep(for: .seconds(2.5))

        XCTAssertTrue(StubURLProtocol.requestedURLs.isEmpty, "Only a changed time filter may force a fetch")
    }

    func testChangingTheTimeFilterAppliesWithoutAFetch() async throws {
        let original = settings.cutoffHours
        defer { settings.cutoffHours = original }
        settings.cutoffHours = 72
        let twoAndAHalfDaysAgo = Date().addingTimeInterval(-60 * 3600)
        StubURLProtocol.responder = { _ in (200, FeedFixture.feed(publishedAt: twoAndAHalfDaysAgo)) }
        await parser.fetchAllFeeds()
        XCTAssertEqual(parser.headlines.count, 2)

        settings.cutoffHours = 24
        try await Task.sleep(for: .seconds(0.2))

        XCTAssertTrue(parser.headlines.isEmpty, "The narrower filter should apply at once")
        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1, "Filtering is local")
    }

    func testReturningFromSettingsFetchesOnlyAfterAChange() async throws {
        await parser.fetchAllFeeds()
        await parser.refreshIfSelectionChanged()
        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1, "Nothing changed")

        settings.selectedCategories.insert("srf_sport_all")
        await parser.refreshIfSelectionChanged()

        XCTAssertEqual(parser.newsItems["srf_sport_all"]?.count, 2)
    }

    func testNewerFetchReplacesTheRunningOne() async throws {
        StubURLProtocol.responseDelay = 0.3
        async let first: Void = parser.fetchAllFeeds()
        try await Task.sleep(for: .seconds(0.1))
        settings.selectedCategories = ["srf_sport_all"]
        await parser.fetchAllFeeds(force: true)
        await first

        XCTAssertEqual(Set(parser.newsItems.keys), ["srf_sport_all"], "Only the current selection should remain")
        XCTAssertTrue(parser.loadingCategories.isEmpty)
        XCTAssertFalse(parser.state.isLoading)
        XCTAssertTrue(parser.failedCategories.isEmpty, "A replaced fetch is not a failure")
    }

    func testFetchedContentIsPersistedAndRestored() async throws {
        let cache = NewsCacheStore(fileName: "test-cache-\(UUID().uuidString).json")
        let writer = RSSFeedParser(settings: settings, urlSession: StubURLProtocol.makeSession(), cache: cache)
        await writer.fetchAllFeeds()
        XCTAssertEqual(writer.newsItems["srf_news_all"]?.count, 2)

        // A fresh launch: same cache, nothing fetched yet.
        let reader = RSSFeedParser(settings: settings, urlSession: StubURLProtocol.makeSession(), cache: cache)
        XCTAssertEqual(reader.state, .idle)
        XCTAssertTrue(reader.newsItems.isEmpty)

        await reader.loadCachedContent()

        XCTAssertEqual(reader.newsItems["srf_news_all"]?.count, 2, "Cached articles should render immediately")
        XCTAssertEqual(reader.newsItems["srf_news_all"]?.first?.title, "Artikel 1")
        XCTAssertNotNil(reader.state.lastUpdate)
        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1, "Restoring should not hit the network")

        await cache.clear()
    }

    func testCachedContentSurvivesAnImageURL() async throws {
        let cache = NewsCacheStore(fileName: "test-cache-\(UUID().uuidString).json")
        StubURLProtocol.responder = { _ in (200, FeedFixture.feedWithImage()) }
        let writer = RSSFeedParser(settings: settings, urlSession: StubURLProtocol.makeSession(), cache: cache)
        await writer.fetchAllFeeds()

        let reader = RSSFeedParser(settings: settings, urlSession: StubURLProtocol.makeSession(), cache: cache)
        await reader.loadCachedContent()

        XCTAssertEqual(
            reader.newsItems["srf_news_all"]?.first?.imageUrl?.absoluteString,
            "https://cdn.test/bild.jpg",
            "Derived fields must round-trip through the cache"
        )
        XCTAssertEqual(reader.newsItems["srf_news_all"]?.first?.cleanDescription, "Mit Bild")

        await cache.clear()
    }

    func testLoadingCacheDoesNotOverwriteFetchedContent() async throws {
        let cache = NewsCacheStore(fileName: "test-cache-\(UUID().uuidString).json")
        let parser = RSSFeedParser(settings: settings, urlSession: StubURLProtocol.makeSession(), cache: cache)
        await parser.fetchAllFeeds()
        let fetched = parser.newsItems

        await parser.loadCachedContent()

        XCTAssertEqual(parser.newsItems, fetched, "Cache restore must not clobber a completed fetch")

        await cache.clear()
    }

    // MARK: - Concurrency

    func testFeedsAreFetchedConcurrently() async throws {
        settings.selectedCategories = Set(
            NewsCategory.available.filter { $0.sourceId == "srf" }.prefix(10).map(\.id)
        )
        // Each feed sleeps, so a sequential run would take 10 x the delay while
        // a bounded-concurrent run takes roughly ceil(10 / maxConcurrent) x it.
        StubURLProtocol.responseDelay = 0.2
        StubURLProtocol.responder = { _ in (200, FeedFixture.feed()) }

        let start = Date()
        await parser.fetchAllFeeds()
        let elapsed = Date().timeIntervalSince(start)

        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 10)
        XCTAssertLessThan(elapsed, 1.0, "10 feeds x 0.2s should overlap, not run sequentially (2.0s)")
        XCTAssertGreaterThan(StubURLProtocol.maxConcurrentRequests, 1, "Fetches should overlap")
        XCTAssertLessThanOrEqual(
            StubURLProtocol.maxConcurrentRequests, RSSFeedParser.maxConcurrentFetches,
            "Concurrency should stay bounded, saw \(StubURLProtocol.maxConcurrentRequests) in flight"
        )
    }

    func testOneSlowFeedDoesNotBlockTheOthers() async throws {
        let slowURL = "https://www.srf.ch/news/bnf/rss/1646"
        settings.selectedCategories = ["srf_news_all", "srf_sport_all", "srf_culture_all"]
        StubURLProtocol.responseDelay = 0
        StubURLProtocol.responder = { request in
            // The slow one still answers, just last.
            if request.url?.absoluteString == slowURL {
                Thread.sleep(forTimeInterval: 0.4)
            }
            return (200, FeedFixture.feed())
        }

        await parser.fetchAllFeeds()

        XCTAssertEqual(parser.newsItems["srf_sport_all"]?.count, 2)
        XCTAssertEqual(parser.newsItems["srf_culture_all"]?.count, 2)
        XCTAssertEqual(parser.newsItems["srf_news_all"]?.count, 2)
        XCTAssertTrue(parser.loadingCategories.isEmpty)
    }

    func testOneFailingFeedDoesNotPreventOthersFromLoading() async throws {
        settings.selectedCategories = ["srf_news_all", "srf_sport_all"]
        StubURLProtocol.responder = { request in
            request.url?.absoluteString.contains("/news/") == true
                ? (500, Data())
                : (200, FeedFixture.feed())
        }

        await parser.fetchAllFeeds()

        XCTAssertEqual(parser.newsItems["srf_sport_all"]?.count, 2, "Healthy feed should still load")
        XCTAssertNil(parser.state.error, "One dead feed must not raise an alert for the whole app")
        XCTAssertEqual(parser.failedCategories, ["srf_news_all"], "It is marked on its row instead")
        XCTAssertFalse(parser.isOffline)
        XCTAssertTrue(parser.loadingCategories.isEmpty, "All spinners should clear")
    }

    func testServerErrorSurfacesAsErrorState() async throws {
        StubURLProtocol.responder = { _ in (500, Data()) }

        await parser.fetchAllFeeds()

        XCTAssertNotNil(parser.state.error, "A 500 should surface as an error state")
        XCTAssertFalse(parser.isOffline, "The server answered, so there is a connection")
        XCTAssertNotEqual(
            parser.state.error?.recoverySuggestion,
            AppError.networkError("").recoverySuggestion,
            "Checking the connection does not help against a server error"
        )
    }

    func testServerErrorKeepsTheArticlesWithoutClaimingToBeOffline() async throws {
        await parser.fetchAllFeeds()
        StubURLProtocol.responder = { _ in (502, Data()) }

        await parser.fetchAllFeeds(force: true)

        XCTAssertEqual(parser.newsItems["srf_news_all"]?.count, 2)
        XCTAssertFalse(parser.isOffline)
        XCTAssertNil(parser.state.error)
        XCTAssertTrue(parser.failedCategories.contains("srf_news_all"))
    }

    func testLosingTheConnectionKeepsTheArticles() async throws {
        await parser.fetchAllFeeds()
        StubURLProtocol.isDisconnected = true

        await parser.fetchAllFeeds(force: true)

        XCTAssertEqual(parser.newsItems["srf_news_all"]?.count, 2)
        XCTAssertTrue(parser.isOffline)
        XCTAssertNil(parser.state.error, "With articles to read there is no need for an alert")
    }

    func testNotAcceptableFeedIsSkippedSilently() async throws {
        StubURLProtocol.responder = { _ in (406, Data()) }

        await parser.fetchAllFeeds()

        XCTAssertNil(parser.state.error, "406 feeds are skipped rather than surfaced")
        XCTAssertEqual(parser.newsItems["srf_news_all"], [])
    }

    func testItemsOlderThanCutoffAreFiltered() async throws {
        settings.cutoffHours = 48
        let old = item("alt", hoursAgo: 72), new = item("neu", hoursAgo: 1)
        StubURLProtocol.responder = { _ in (200, self.rssFeed([old, new])) }

        await parser.fetchAllFeeds()

        XCTAssertEqual(parser.items(for: "srf_news_all").map(\.title), ["neu"])
        XCTAssertEqual(parser.headlines.map(\.item.title), ["neu"])
    }

    func testQuietCategoryShowsItsLatestArticles() async throws {
        settings.cutoffHours = 48
        StubURLProtocol.responder = { _ in
            (200, self.rssFeed((1...9).map { self.item("Artikel \($0)", hoursAgo: 100 + $0) }))
        }

        await parser.fetchAllFeeds()

        XCTAssertEqual(
            parser.items(for: "srf_news_all").map(\.title),
            (1...5).map { "Artikel \($0)" },
            "An empty category looks broken, so the latest few stay visible"
        )
        XCTAssertTrue(parser.headlines.isEmpty, "The merged list sticks to the time filter")
    }

    func testRepeatedArticlesInAFeedAreDropped() async throws {
        StubURLProtocol.responder = { _ in
            (200, self.rssFeed([self.item("A", hoursAgo: 1), self.item("A", hoursAgo: 1)]))
        }

        await parser.fetchAllFeeds()

        XCTAssertEqual(parser.newsItems["srf_news_all"]?.count, 1)
    }

    // MARK: - Atom

    func testParsesAtomEntries() async throws {
        let items = try await parseTestFeed("""
            <?xml version="1.0" encoding="UTF-8"?>
            <feed xmlns="http://www.w3.org/2005/Atom"><title>Watson</title>
            <link rel="self" href="https://www.watson.ch/feed"/>
            <entry>
                <published>2026-12-30T12:34:47Z</published><updated>2026-12-30T13:00:00Z</updated>
                <title>Der Vulkan</title>
                <content type="html">&lt;img src="https://cdn.test/v.jpg" /&gt;&lt;p&gt;Lang&lt;/p&gt;</content>
                <description>Kurz</description>
                <link rel="alternate" type="text/html" href="https://www.watson.ch/1"/>
                <link rel="replies" href="https://www.watson.ch/1/kommentare"/>
                <id>https://www.watson.ch/!1</id>
                <author><name>Jemand</name></author>
            </entry></feed>
            """.data(using: .utf8)!)

        let item = try XCTUnwrap(items.first)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(item.title, "Der Vulkan")
        XCTAssertEqual(item.cleanDescription, "Kurz")
        XCTAssertEqual(item.link, "https://www.watson.ch/1")
        XCTAssertEqual(item.guid, "https://www.watson.ch/!1")
        XCTAssertEqual(item.imageUrl?.absoluteString, "https://cdn.test/v.jpg")
        XCTAssertEqual(item.pubDate, try Date("2026-12-30T12:34:47Z", strategy: .iso8601))
    }

    func testMissingGuidFallsBackToTheLink() async throws {
        let items = try await parseTestFeed(feed(withItemBody: "<title>T</title><link>https://test.ch/1</link>"))

        XCTAssertEqual(items.first?.guid, "https://test.ch/1")
    }

    // MARK: - Parse-time derivation

    func testParsesPubDateFromRFC822() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description>Text</description>
            <pubDate>Wed, 10 Jun 2026 14:30:00 +0200</pubDate>
            <link>https://test.com/a</link>
            <guid>g1</guid>
        """))

        var components = DateComponents()
        components.year = 2026; components.month = 6; components.day = 10
        components.hour = 14; components.minute = 30
        components.timeZone = TimeZone(secondsFromGMT: 2 * 3600)
        let expected = Calendar(identifier: .gregorian).date(from: components)

        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.pubDate, expected)
    }

    /// 24 heures publishes ISO 8601 instead of RFC 822.
    func testParsesPubDateFromISO8601() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Mit Millisekunden</title>
            <pubDate>2026-12-29T16:21:15.000Z</pubDate>
            <guid>g1</guid>
        </item>
        <item>
            <title>Ohne Millisekunden</title>
            <pubDate>2026-12-29T17:21:15+01:00</pubDate>
            <guid>g2</guid>
        """))

        let expected = Date(timeIntervalSince1970: 1_798_561_275)
        XCTAssertEqual(items.map(\.pubDate), [expected, expected])
    }

    /// The 20 Minuten feeds occasionally carry a broken video entry that has
    /// no title, an "Invalid Date" and a link to /undefined.
    func testItemWithoutTitleIsDropped() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <link>https://www.20min.ch/undefined</link>
            <guid>https://www.20min.ch/undefined</guid>
            <pubDate>Invalid Date</pubDate>
        </item>
        <item>
            <title>Titel</title>
            <guid>g1</guid>
        """))

        XCTAssertEqual(items.map(\.guid), ["g1"])
    }

    /// Le Temps escapes its descriptions twice, so entities survive the XML parse.
    func testCleanDescriptionDecodesHTMLEntities() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description><![CDATA[<p>L&#39;art &amp; la vie&nbsp;: 1 &lt; 2</p>]]></description>
            <guid>g1</guid>
        """))

        XCTAssertEqual(items.first?.cleanDescription, "L'art & la vie : 1 < 2")
    }

    func testCleanDescriptionDecodesDoublyEscapedEntities() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description><![CDATA[Le 4&amp;nbsp;janvier]]></description>
            <guid>g1</guid>
        """))

        XCTAssertEqual(items.first?.cleanDescription, "Le 4 janvier")
    }

    func testCleanDescriptionStripsMarkupAndCollapsesWhitespace() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description>&lt;p&gt;Erster   Satz.&lt;/p&gt;&lt;br/&gt;&lt;p&gt;Zweiter
            Satz.&lt;/p&gt;</description>
            <guid>g1</guid>
        """))

        XCTAssertEqual(items.first?.cleanDescription, "Erster Satz. Zweiter Satz.")
    }

    func testCleanDescriptionKeepsWordsWithInlineMarkupTogether() {
        XCTAssertEqual(NewsItem.stripHTML(from: "<p>à <b>pied</b>.</p><p>Par<i>mi</i> eux</p>"), "à pied. Parmi eux")
    }

    func testImageUrlPrefersDescriptionImageOverMediaAndEnclosure() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description>&lt;img src="https://cdn.test/from-description.jpg"/&gt;Text</description>
            <media:content url="https://cdn.test/from-media.jpg" type="image/jpeg"/>
            <enclosure url="https://cdn.test/from-enclosure.jpg" type="image/jpeg"/>
            <guid>g1</guid>
        """))

        XCTAssertEqual(items.first?.imageUrl?.absoluteString, "https://cdn.test/from-description.jpg")
    }

    func testImageUrlFallsBackThroughMediaThumbnailAndEnclosure() async throws {
        let mediaThumbnail = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description>Kein Bild im Text</description>
            <media:thumbnail url="https://cdn.test/thumb.jpg"/>
            <enclosure url="https://cdn.test/enclosure.jpg" type="image/jpeg"/>
            <guid>g1</guid>
        """))
        XCTAssertEqual(mediaThumbnail.first?.imageUrl?.absoluteString, "https://cdn.test/thumb.jpg")

        let enclosureOnly = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description>Kein Bild im Text</description>
            <enclosure url="https://cdn.test/enclosure.jpg" type="image/jpeg"/>
            <guid>g1</guid>
        """))
        XCTAssertEqual(enclosureOnly.first?.imageUrl?.absoluteString, "https://cdn.test/enclosure.jpg")
    }

    func testImageUrlIsNilWhenFeedCarriesNoImage() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description>Nur Text</description>
            <guid>g1</guid>
        """))
        XCTAssertNil(items.first?.imageUrl)
    }

    func testWebPImageIsRewrittenToJPEGForWatchOS() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description>Text</description>
            <media:content url="https://cdn.test/bild.webp" type="image/webp"/>
            <guid>g1</guid>
        """))
        XCTAssertEqual(items.first?.imageUrl?.absoluteString, "https://cdn.test/bild.jpg")
    }

    func testDescriptionNoLongerCarriesSyntheticEnclosure() async throws {
        let items = try await parseTestFeed(feed(withItemBody: """
            <title>Titel</title>
            <description>Text</description>
            <enclosure url="https://cdn.test/bild.jpg" type="image/jpeg"/>
            <guid>g1</guid>
        """))
        XCTAssertEqual(items.first?.description, "Text")
    }

    // Helper methods
    nonisolated private func item(_ title: String, hoursAgo: Int) -> String {
        let date = Date().addingTimeInterval(Double(-hoursAgo) * 3600).formatted(.iso8601)
        return "<item><title>\(title)</title><link>https://test.ch/\(title)</link><guid>\(title)</guid><pubDate>\(date)</pubDate></item>"
    }

    nonisolated private func rssFeed(_ items: [String]) -> Data {
        Data("<rss version=\"2.0\"><channel>\(items.joined())</channel></rss>".utf8)
    }

    private func feed(withItemBody itemBody: String) -> Data {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/">
            <channel>
                <item>
                \(itemBody)
                </item>
            </channel>
        </rss>
        """.data(using: .utf8)!
    }

    private func parseTestFeed(_ data: Data) async throws -> [NewsItem] {
        let parser = XMLParser(data: data)
        let delegate = RSSParserDelegate()
        parser.delegate = delegate

        XCTAssertTrue(parser.parse(), "Should parse valid RSS feed")
        return delegate.newsItems
    }
}

/// Collects published states so a test can assert on the whole transition
/// sequence instead of sampling at one moment.
private final class StateRecorder {
    private(set) var states: [LoadingState] = []

    func append(_ state: LoadingState) {
        states.append(state)
    }
}

