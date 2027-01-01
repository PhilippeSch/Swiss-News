import XCTest
@testable import Swiss_News_Watch_App

@MainActor
final class ArticleOfflineTests: XCTestCase {
    private var directory: URL!
    private var store: ArticleStore!
    private var loader: ArticleLoader!
    private var prefetcher: ArticlePrefetcher!

    override func setUp() async throws {
        StubURLProtocol.reset()
        StubURLProtocol.responder = { _ in (200, Self.page) }
        directory = URL.temporaryDirectory.appending(path: "articles-\(UUID().uuidString)")
        store = ArticleStore(directory: directory)
        loader = ArticleLoader(session: StubURLProtocol.makeSession(), store: store)
        prefetcher = ArticlePrefetcher(loader: loader)
    }

    override func tearDown() async throws {
        prefetcher.cancel()
        StubURLProtocol.reset()
        try? FileManager.default.removeItem(at: directory)
    }

    private nonisolated static let page = Data("<article><p>Der ganze Text.</p></article>".utf8)

    func testPrefetchedArticlesSurviveARelaunch() async {
        prefetcher.start(links: ["https://a.ch/1", "https://a.ch/2"], keeping: ["https://a.ch/1", "https://a.ch/2"])
        await prefetcher.waitUntilFinished()

        let reopened = ArticleStore(directory: directory)
        let saved = await reopened.load("https://a.ch/1")
        let missing = await reopened.missing(from: ["https://a.ch/1", "https://a.ch/2", "https://a.ch/3"])
        XCTAssertEqual(saved?.article.text, "Der ganze Text.")
        XCTAssertEqual(missing, ["https://a.ch/3"])
        XCTAssertFalse(prefetcher.isSaving)
    }

    func testFeedsCountAsUpdatedWhileTextsAreStillBeingSaved() async throws {
        let settings = Settings()
        settings.selectedSources = ["srf"]
        settings.selectedCategories = ["srf_news_all"]
        StubURLProtocol.responder = { _ in (200, FeedFixture.feed()) }
        StubURLProtocol.hangs = { $0.url?.host() == "test.ch" }
        let parser = RSSFeedParser(
            settings: settings, urlSession: StubURLProtocol.makeSession(), cache: nil, prefetcher: prefetcher
        )

        await parser.fetchAllFeeds()
        // Saving starts with low priority, so give it time on a busy computer.
        for _ in 0..<50 where !prefetcher.isSaving {
            try await Task.sleep(for: .seconds(0.1))
        }

        XCTAssertTrue(prefetcher.isSaving)
        XCTAssertFalse(parser.state.isLoading)
        XCTAssertNotNil(parser.state.lastUpdate)
    }

    func testSavedArticlesAreNotDownloadedAgain() async {
        for _ in 0..<2 {
            prefetcher.start(links: ["https://a.ch/1"], keeping: ["https://a.ch/1"])
            await prefetcher.waitUntilFinished()
        }
        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1)
    }

    func testTextsOfUnlistedArticlesAreDeleted() async {
        await store.save(ArticleText(text: "alt", subtitles: [], isPaywalled: false), for: "https://a.ch/alt")

        prefetcher.start(links: [], keeping: ["https://a.ch/1"])
        await prefetcher.waitUntilFinished()

        let old = await store.load("https://a.ch/alt")
        XCTAssertNil(old)
    }

    func testUnreadablePageIsNotTriedAgain() async {
        StubURLProtocol.responder = { _ in (404, Data()) }
        for _ in 0..<2 {
            prefetcher.start(links: ["https://a.ch/1"], keeping: [])
            await prefetcher.waitUntilFinished()
        }
        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1)
    }

    func testTextsLoadOnlyAfterAllFeeds() async throws {
        let settings = Settings()
        settings.selectedSources = ["srf"]
        settings.selectedCategories = ["srf_news_all", "srf_sport_all", "srf_culture_all"]
        StubURLProtocol.responder = { request in
            request.url?.host() == "test.ch" ? (200, Self.page) : (200, FeedFixture.feed())
        }
        let parser = RSSFeedParser(
            settings: settings, urlSession: StubURLProtocol.makeSession(), cache: nil, prefetcher: prefetcher
        )

        await parser.fetchAllFeeds()
        await prefetcher.waitUntilFinished()

        let hosts = StubURLProtocol.requestedURLs.compactMap { $0.host() }
        XCTAssertEqual(hosts, Array(repeating: "www.srf.ch", count: 3) + Array(repeating: "test.ch", count: 2))
    }
}

final class ArticleExtractorTests: XCTestCase {
    private func extract(_ html: String, _ url: String = "https://www.example.ch/a") throws -> ArticleText {
        try ArticleExtractor.extract(html: html, url: URL(string: url)!)
    }

    func testKeepsReadingOrderAndSkipsClutter() throws {
        let article = try extract("""
            <nav><p>Menü</p></nav><article><p>Eins.</p><ul><li>Punkt</li><li><a href="/x">Mehr dazu</a></li></ul>
            <figure><p>Bildlegende</p></figure><p>Zwei.</p><p>Weitere Newsletter</p></article>
            """)
        XCTAssertEqual(article.text, "Eins.\n\n• Punkt\n\nZwei.")
        XCTAssertFalse(article.isPaywalled)
    }

    func testSwissinfoToolsAreNotPartOfTheArticle() throws {
        let html = """
        <div class="article-main">
          <div class="read-aloud"><ul><li>English (US)</li><li>English (British)</li></ul></div>
          <p>+Get the most important news from Switzerland in your inbox</p>
          <p>Erster Absatz.</p>
          <div class="links-list"><ul><li>Noch ein Artikel</li></ul></div>
          <p>Zweiter Absatz.</p>
        </div>
        """

        let article = try extract(html, "https://www.swissinfo.ch/eng/1")

        XCTAssertEqual(article.text, "Erster Absatz.\n\nZweiter Absatz.")
    }

    func testRSIInfoBarIsNotPartOfTheArticle() throws {
        let html = """
        <article>
          <ul><li class="infobarElement flex">22 minuti fa</li><li class="infobarElement flex">Reuters</li></ul>
          <p>Primo paragrafo.</p>
        </article>
        """

        let article = try extract(html, "https://www.rsi.ch/s/1")

        XCTAssertEqual(article.text, "Primo paragrafo.")
    }

    func testPicksTheFullestArticleElement() throws {
        let article = try extract("<article><p>Teaser</p></article><article><p>Der eigentliche Artikel.</p></article>")
        XCTAssertEqual(article.text, "Der eigentliche Artikel.")
    }

    func testNZZSubtitlesAreMarked() throws {
        let article = try extract(
            "<div componenttype='subtitle'>Titel</div><div componenttype='p'>Text</div>", "https://www.nzz.ch/a"
        )
        XCTAssertEqual(article.text, "Titel\n\nText")
        XCTAssertEqual(article.subtitles, ["Titel"])
    }

    func testShortSubscriberArticleIsPaywalled() throws {
        let marker = "<script type=\"application/ld+json\">{\"isAccessibleForFree\": \"False\"}</script>"
        XCTAssertTrue(try extract(marker + "<article><p>Anriss</p></article>").isPaywalled)
        XCTAssertEqual(try extract(marker).text, "", "No text at all is still a paywall, not an error")

        let long = String(repeating: "Text ", count: 300)
        XCTAssertFalse(try extract(marker + "<article><p>\(long)</p></article>").isPaywalled)
    }

    func testPageWithoutTextThrows() {
        XCTAssertThrowsError(try extract("<div>nichts</div>"))
    }

    func testHostRulesDoNotMatchLookalikeDomains() throws {
        let html = "<article><p>Artikel</p></article><div class='block_html'><p>Block</p></div>"
        XCTAssertEqual(try extract(html, "https://www.tio.ch/1").text, "Block")
        XCTAssertEqual(try extract(html, "https://www.studio-tio.ch/1").text, "Artikel")
    }
}
