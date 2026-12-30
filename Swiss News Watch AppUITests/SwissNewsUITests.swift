import XCTest

/// End-to-end coverage of the main flows, driven against canned feeds
/// (`-UITesting`) so runs do not depend on the network or on live headlines.
final class SwissNewsUITests: XCTestCase {
    private var app: XCUIApplication!
    private let timeout: TimeInterval = 20

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = [UITestLaunch.argument]
        app.launch()
    }

    override func tearDownWithError() throws {
        app.terminate()
        app = nil
    }

    // MARK: - Launch

    func testHomeScreenShowsHeaderAndCategories() throws {
        XCTAssertTrue(app.staticTexts["Swiss News"].waitForExistence(timeout: timeout), "Header should appear")

        let firstCategory = categoryRow("srf_news_all")
        XCTAssertTrue(firstCategory.waitForExistence(timeout: timeout), "Seeded categories should be listed")
    }

    func testWelcomeScreenIsSkippedForASeededInstall() throws {
        XCTAssertTrue(app.staticTexts["Swiss News"].waitForExistence(timeout: timeout))
        XCTAssertFalse(
            app.staticTexts["Willkommen bei Swiss News 👋"].exists,
            "A seeded install should go straight to the feed"
        )
    }

    func testEverySeededCategoryEventuallyLoads() throws {
        let firstCategory = categoryRow("srf_news_all")
        XCTAssertTrue(firstCategory.waitForExistence(timeout: timeout))

        // Spinners clear as each feed lands; the unread count replaces them.
        let expectedCount = "\(UITestLaunch.articlesPerCategory)"
        XCTAssertTrue(
            app.staticTexts[expectedCount].waitForExistence(timeout: timeout),
            "A category should end up showing its unread count"
        )
    }

    func testWithoutConnectionTheSavedArticlesStayReadable() throws {
        XCTAssertTrue(categoryRow("srf_news_all").waitForExistence(timeout: timeout))
        let count = app.staticTexts["\(UITestLaunch.articlesPerCategory)"]
        XCTAssertTrue(count.waitForExistence(timeout: timeout))
        let updated = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Aktualisiert'")).firstMatch
        XCTAssertTrue(updated.waitForExistence(timeout: timeout), "Everything should be saved by now")

        app.terminate()
        app.launchArguments = [UITestLaunch.noConnectionArgument]
        app.launch()

        let offline = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Offline'")).firstMatch
        XCTAssertTrue(offline.waitForExistence(timeout: 12), "The app should give up soon")
        openFirstCategory()
        XCTAssertFalse(app.activityIndicators.firstMatch.exists, "Nothing may keep loading")
        firstReadButton().tap()
        let text = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Erster Absatz'")).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 3), "The saved text needs no connection")
    }

    // MARK: - Category and article flow

    func testOpeningACategoryShowsItsArticles() throws {
        let category = categoryRow("srf_news_all")
        XCTAssertTrue(category.waitForExistence(timeout: timeout))
        category.tap()

        let list = app.otherElements["articleList"]
        XCTAssertTrue(list.waitForExistence(timeout: timeout), "Article list should appear")
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Testartikel'")).firstMatch
                .waitForExistence(timeout: timeout),
            "Stubbed articles should be rendered"
        )
    }

    func testReadingAnArticleOpensTheDetailView() throws {
        openFirstCategory()

        let readButton = firstReadButton()
        readButton.tap()

        XCTAssertTrue(
            app.scrollViews["articleDetailView"].waitForExistence(timeout: timeout),
            "Article detail view should open"
        )
    }

    func testReadArticleIsMarkedAsReadOnReturn() throws {
        let row = categoryRow("srf_news_all")
        XCTAssertTrue(row.waitForExistence(timeout: timeout))

        let before = try XCTUnwrap(
            unreadCount(of: row),
            "Row label should end in the unread count, got '\(row.label)'"
        )
        XCTAssertEqual(before, UITestLaunch.articlesPerCategory, "All articles start unread")

        row.tap()
        firstReadButton().tap()
        XCTAssertTrue(app.scrollViews["articleDetailView"].waitForExistence(timeout: timeout))

        goBack()
        XCTAssertTrue(app.otherElements["articleList"].waitForExistence(timeout: timeout))
        goBack()

        XCTAssertTrue(row.waitForExistence(timeout: timeout))

        // The badge updates once the read state propagates.
        let deadline = Date().addingTimeInterval(timeout)
        var after = unreadCount(of: row)
        while (after ?? before) >= before, Date() < deadline {
            usleep(200_000)
            after = unreadCount(of: row)
        }

        XCTAssertLessThan(
            try XCTUnwrap(after), before,
            "Unread count should drop after reading an article"
        )
    }

    // MARK: - Scroll restoration (issue #18)

    func testReturningFromALowerCategoryKeepsItOnScreen() throws {
        let lastCategoryId = UITestLaunch.lastCategoryId
        let lastCategory = categoryRow(lastCategoryId)

        XCTAssertTrue(categoryRow("srf_news_all").waitForExistence(timeout: timeout))

        // Reach a category in the lower part of the home screen.
        scrollTo(lastCategory)
        XCTAssertTrue(lastCategory.isHittable, "Should be able to reach the lower category")

        lastCategory.tap()
        XCTAssertTrue(app.otherElements["articleList"].waitForExistence(timeout: timeout))

        goBack()

        XCTAssertTrue(lastCategory.waitForExistence(timeout: timeout))
        XCTAssertTrue(
            lastCategory.isHittable,
            "Returning should land back at the category, not at the top of the list"
        )
    }

    // MARK: - Settings

    func testSettingsOpensAndClosesAgain() throws {
        openSettings()
        goBack()

        // Reaching settings scrolls to the bottom, so the header is not
        // rendered until the list is scrolled back up.
        var attempts = 0
        while !app.staticTexts["Swiss News"].exists && attempts < 8 {
            app.swipeDown()
            attempts += 1
        }

        XCTAssertTrue(
            app.staticTexts["Swiss News"].waitForExistence(timeout: timeout),
            "Should return to the home screen"
        )
    }

    func testTimeFilterIsPresentInSettings() throws {
        openSettings()

        XCTAssertTrue(
            app.staticTexts["Zeitraum"].waitForExistence(timeout: timeout),
            "Time filter should be offered in settings"
        )
    }

    func testCategoriesCanBeChangedInSettings() throws {
        openSettings()
        app.buttons["sourcesButton"].tap()

        let nzz = app.buttons["sourceRow_nzz"]
        XCTAssertTrue(nzz.waitForExistence(timeout: timeout), "NZZ should lead the list")
        nzz.tap()

        let enabled = app.switches["sourceEnabled"]
        XCTAssertTrue(enabled.waitForExistence(timeout: timeout))
        enabled.tap()
        XCTAssertTrue(
            app.switches["categoryToggle_nzz_news_top"].waitForExistence(timeout: timeout),
            "An enabled source should offer its categories"
        )
    }

    // MARK: - Mixed list

    func testAllHeadlinesShowsArticlesWithTheirSource() throws {
        let row = app.buttons["allHeadlinesRow"]
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        XCTAssertTrue(categoryRow("srf_news_all").waitForExistence(timeout: timeout))
        row.tap()

        XCTAssertTrue(app.otherElements["articleList"].waitForExistence(timeout: timeout))
        XCTAssertTrue(app.staticTexts["SRF"].firstMatch.waitForExistence(timeout: timeout))
    }

    func testReadArticleMovesDownInAllHeadlines() throws {
        let row = app.buttons["allHeadlinesRow"]
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        XCTAssertTrue(categoryRow("srf_news_all").waitForExistence(timeout: timeout))
        row.tap()

        let readButton = firstReadButton()
        let readRowId = readButton.identifier
        XCTAssertTrue(readRowId.hasPrefix("articleRow_"), "Got '\(readRowId)'")
        readButton.tap()
        XCTAssertTrue(
            app.scrollViews["articleDetailView"].waitForExistence(timeout: timeout),
            "The article should stay open although it now counts as read"
        )
        goBack()

        XCTAssertTrue(app.otherElements["articleList"].waitForExistence(timeout: timeout))
        let readRow = app.buttons.matching(identifier: readRowId).firstMatch
        XCTAssertTrue(readRow.waitForNonExistence(timeout: timeout), "The read article should leave the top")
        XCTAssertNotEqual(firstReadButton().identifier, readRowId)
    }

    // MARK: - Welcome screen

    func testWelcomeScreenLeadsToTheFeedInTwoSteps() throws {
        app.terminate()
        app.launchArguments = [UITestLaunch.argument, UITestLaunch.firstLaunchArgument, "-AppleLanguages", "(de)"]
        app.launch()

        XCTAssertTrue(app.switches["language_de"].waitForExistence(timeout: timeout))
        XCTAssertEqual(app.switches["language_de"].value as? String, "1", "The watch's language is preselected")
        scrollTo(app.buttons["onboardingContinue"]).tap()

        let nzz = app.switches["source_nzz"]
        XCTAssertTrue(nzz.waitForExistence(timeout: timeout))
        XCTAssertEqual(nzz.value as? String, "1", "NZZ is preselected")
        scrollTo(app.buttons["onboardingDone"]).tap()

        XCTAssertTrue(categoryRow("nzz_news_top").waitForExistence(timeout: timeout), "NZZ should come first")
    }

    func testChangedTimeFilterAppliesOnReturningHome() throws {
        let row = categoryRow("srf_news_swiss")
        XCTAssertTrue(categoryRow("srf_news_all").waitForExistence(timeout: timeout))
        scrollTo(row)
        let withOlderArticle = UITestLaunch.articlesPerCategory + 1
        XCTAssertTrue(waitForUnreadCount(withOlderArticle, of: row), "48 hours include the older article")

        openSettings()
        app.staticTexts["Zeitraum"].tap()
        let day = app.buttons["24 Stunden"]
        XCTAssertTrue(day.waitForExistence(timeout: timeout), "The time spans should be offered")
        day.tap()

        // Choosing an option may already lead back to the settings.
        var attempts = 0
        while !app.buttons["settingsButton"].exists && attempts < 3 {
            goBack()
            attempts += 1
            _ = app.buttons["settingsButton"].waitForExistence(timeout: 3)
        }
        scrollTo(row)

        XCTAssertTrue(
            waitForUnreadCount(UITestLaunch.articlesPerCategory, of: row),
            "24 hours should drop the older article at once, got '\(row.label)'"
        )
    }

    // MARK: - Refresh

    func testPullToRefreshKeepsContentOnScreen() throws {
        let category = categoryRow("srf_news_all")
        XCTAssertTrue(category.waitForExistence(timeout: timeout))

        app.swipeDown()

        XCTAssertTrue(
            category.waitForExistence(timeout: timeout),
            "Content should survive a refresh"
        )
    }

    // MARK: - Helpers

    private func categoryRow(_ id: String) -> XCUIElement {
        app.buttons["categoryRow_\(id)"]
    }

    /// Looks further down first, then back up to the top. Rows off the screen
    /// do not exist, and a fast swipe can jump past the one wanted.
    @discardableResult
    private func scrollTo(_ element: XCUIElement) -> XCUIElement {
        var attempts = 0
        while !(element.exists && element.isHittable) && attempts < 30 {
            if attempts < 12 {
                app.swipeUp(velocity: .slow)
            } else {
                app.swipeDown(velocity: .slow)
            }
            attempts += 1
        }
        XCTAssertTrue(element.exists, "Should be able to scroll to \(element)")
        return element
    }

    private func waitForUnreadCount(_ expected: Int, of row: XCUIElement) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if row.exists, unreadCount(of: row) == expected { return true }
            usleep(200_000)
        }
        return false
    }

    private func openFirstCategory() {
        let category = categoryRow("srf_news_all")
        XCTAssertTrue(category.waitForExistence(timeout: timeout), "First category should exist")
        category.tap()
    }

    /// Matched by label, not identifier: ArticleRowView's `articleRow_<guid>`
    /// identifier propagates onto its children, so every element in the row —
    /// including this button — reports that identifier instead of its own. The
    /// row's title and image also fill the screen, so scroll until it shows up.
    @discardableResult
    private func firstReadButton() -> XCUIElement {
        XCTAssertTrue(app.otherElements["articleList"].waitForExistence(timeout: timeout), "Articles should load")

        let readButton = app.buttons.matching(NSPredicate(format: "label == %@", "Lesen")).firstMatch

        var attempts = 0
        while !readButton.exists && attempts < 8 {
            app.swipeUp()
            attempts += 1
        }

        XCTAssertTrue(readButton.waitForExistence(timeout: timeout), "Read button should be reachable")
        return readButton
    }

    /// Category rows label themselves "Titel, N" where N is the unread count.
    private func unreadCount(of row: XCUIElement) -> Int? {
        guard let trailing = row.label.split(separator: ",").last else { return nil }
        return Int(trailing.trimmingCharacters(in: .whitespaces))
    }

    private func openSettings() {
        let settingsButton = app.buttons["settingsButton"]

        var attempts = 0
        while !settingsButton.exists && attempts < 8 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(settingsButton.waitForExistence(timeout: timeout), "Settings button should be reachable")
        settingsButton.tap()

        XCTAssertTrue(
            app.staticTexts["Artikel Filter"].waitForExistence(timeout: timeout),
            "Settings screen should open"
        )
    }

    private func goBack() {
        let backButton = app.navigationBars.buttons.firstMatch
        if backButton.waitForExistence(timeout: timeout) {
            backButton.tap()
        } else {
            app.swipeRight()
        }
    }
}

/// Mirrors the app-side UITestSupport values; the app target is not importable
/// from the UI test bundle.
enum UITestLaunch {
    static let argument = "-UITesting"
    static let firstLaunchArgument = "-UITestingFirstLaunch"
    static let noConnectionArgument = "-SimulateNoConnection"
    static let articlesPerCategory = 4
    static let lastCategoryId = "srf_knowledge_all"
}
