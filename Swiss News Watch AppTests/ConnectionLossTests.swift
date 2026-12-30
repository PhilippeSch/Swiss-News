import XCTest
@testable import Swiss_News_Watch_App

/// What happens when the watch reaches neither its phone nor any network.
@MainActor
final class ConnectionLossTests: XCTestCase {
    private var settings: Settings!
    private var parser: RSSFeedParser!

    override func setUp() async throws {
        Settings.resetAllSettings()
        StubURLProtocol.reset()
        StubURLProtocol.responder = { _ in (200, FeedFixture.feed()) }

        settings = Settings()
        settings.selectedSources = ["srf"]
        settings.selectedCategories = Set(
            NewsCategory.available.filter { $0.sourceId == "srf" }.prefix(10).map(\.id)
        )
        parser = makeParser()
    }

    override func tearDown() async throws {
        StubURLProtocol.reset()
        Settings.resetAllSettings()
    }

    private func makeParser() -> RSSFeedParser {
        RSSFeedParser(
            settings: settings, urlSession: StubURLProtocol.makeSession(), cache: nil, connectionTimeout: 0.4
        )
    }

    private func loseConnection() {
        StubURLProtocol.hangs = { _ in true }
    }

    // MARK: - Refreshing

    func testRefreshGivesUpWhenNoServerAnswers() async throws {
        await parser.fetchAllFeeds()
        let lastUpdate = parser.state.lastUpdate
        let answeredRequests = StubURLProtocol.requestedURLs.count
        loseConnection()

        let start = Date()
        await parser.fetchAllFeeds(force: true)

        XCTAssertLessThan(Date().timeIntervalSince(start), 2, "Must not wait for every single feed")
        XCTAssertLessThanOrEqual(
            StubURLProtocol.requestedURLs.count - answeredRequests, RSSFeedParser.maxConcurrentFetches,
            "No further feeds may be tried without a connection"
        )
        XCTAssertTrue(parser.isOffline)
        XCTAssertEqual(parser.state, .loaded(try XCTUnwrap(lastUpdate)), "The time of the last update stays")
        XCTAssertEqual(parser.newsItems.count, 10, "The articles stay")
        XCTAssertTrue(parser.failedCategories.isEmpty, "The header says it once, not every row")
        XCTAssertTrue(parser.loadingCategories.isEmpty)
    }

    func testRowsShowNoSpinnerBeforeAServerAnswers() async throws {
        loseConnection()
        async let fetch: Void = parser.fetchAllFeeds()
        try await Task.sleep(for: .seconds(0.15))

        XCTAssertTrue(parser.state.isLoading)
        XCTAssertTrue(parser.loadingCategories.isEmpty)
        await fetch
    }

    func testFirstStartWithoutConnectionReportsAnError() async throws {
        loseConnection()
        await parser.fetchAllFeeds()

        XCTAssertNotNil(parser.state.error, "There is nothing to read, so say why")
        XCTAssertTrue(parser.isOffline)
    }

    func testAutomaticCheckStaysInTheBackgroundWhileOffline() async throws {
        await parser.fetchAllFeeds()
        loseConnection()
        await parser.fetchAllFeeds(force: true)

        async let check: Void = parser.fetchAllFeeds()
        try await Task.sleep(for: .seconds(0.15))

        XCTAssertFalse(parser.state.isLoading, "Raising the wrist must not start the spinner again")
        XCTAssertTrue(parser.isOffline)
        await check
    }

    func testAutomaticCheckNoticesTheConnectionIsBack() async throws {
        await parser.fetchAllFeeds()
        loseConnection()
        await parser.fetchAllFeeds(force: true)
        StubURLProtocol.hangs = nil

        await parser.fetchAllFeeds()

        XCTAssertFalse(parser.isOffline)
        XCTAssertEqual(parser.newsItems.count, 10)
    }

    func testOneUnreachablePublisherIsNoLostConnection() async throws {
        let srf = NewsCategory.available.filter { $0.sourceId == "srf" }.prefix(9).map(\.id)
        settings.selectedSources = ["srf", "tio"]
        settings.selectedCategories = Set(srf + ["tio_news_all"])
        StubURLProtocol.hangs = { $0.url?.host()?.contains("srf") == true }

        let fetch = Task { await parser.fetchAllFeeds() }
        try await Task.sleep(for: .seconds(1))

        XCTAssertFalse(parser.isOffline)
        XCTAssertEqual(parser.newsItems["tio_news_all"]?.count, 2)
        fetch.cancel()
        parser.reset()
    }

    // MARK: - Noticing it between two refreshes

    func testFailedRequestElsewhereLeadsToACheck() async throws {
        await parser.fetchAllFeeds()
        parser.forgetLastConnectionCheck()
        loseConnection()

        await parser.checkConnection()

        XCTAssertTrue(parser.isOffline, "The last refresh is recent, but the connection is gone")
    }

    func testChecksAreNotRepeatedAllTheTime() async throws {
        await parser.fetchAllFeeds()
        let requests = StubURLProtocol.requestedURLs.count

        await parser.checkConnection()

        XCTAssertEqual(StubURLProtocol.requestedURLs.count, requests, "It was just checked")
    }

    func testWhichErrorsMeanThereIsNoConnection() {
        XCTAssertTrue(URLError(.notConnectedToInternet).isWithoutNetwork)
        XCTAssertTrue(URLError(.dataNotAllowed).isWithoutNetwork)
        XCTAssertFalse(URLError(.timedOut).isWithoutNetwork, "Might be a single slow server")
        XCTAssertTrue(URLError(.timedOut).isConnectionFailure)
        XCTAssertTrue(URLError(.cannotFindHost).isConnectionFailure)
        XCTAssertFalse(URLError(.cancelled).isConnectionFailure)
        XCTAssertFalse(URLError(.badServerResponse).isConnectionFailure)
    }

    // MARK: - Images

    private var photo: Data {
        UIGraphicsBeginImageContextWithOptions(CGSize(width: 20, height: 20), true, 1)
        defer { UIGraphicsEndImageContext() }
        return UIGraphicsGetImageFromCurrentImageContext()!.jpegData(compressionQuality: 0.8)!
    }

    private func makeImageStore() -> URLCache {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        return URLCache(memoryCapacity: 0, diskCapacity: 10_000_000, directory: directory)
    }

    func testSeenImageIsAvailableWithoutConnection() async throws {
        let data = photo
        StubURLProtocol.responder = { _ in (200, data) }
        let store = makeImageStore()
        let url = try XCTUnwrap(URL(string: "https://cdn.test/a.webp"))
        XCTAssertNil(ArticleImageLoader.saved(url, in: store))

        _ = try await ArticleImageLoader.load(url, using: StubURLProtocol.makeSession(), savingTo: store)

        XCTAssertNotNil(ArticleImageLoader.saved(url, in: store))
    }

    func testImageIsRequestedOnlyOnceWithoutConnection() async throws {
        StubURLProtocol.isDisconnected = true
        let url = try XCTUnwrap(URL(string: "https://cdn.test/a.webp"))

        do {
            _ = try await ArticleImageLoader.load(
                url, using: StubURLProtocol.makeSession(), savingTo: makeImageStore()
            )
            XCTFail("There is no connection")
        } catch {
            XCTAssertEqual(error as? ArticleImageLoader.LoadError, .noConnection)
        }
        XCTAssertEqual(StubURLProtocol.requestedURLs.count, 1, "The original will not answer either")
    }
}
