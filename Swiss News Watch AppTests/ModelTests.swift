import XCTest
@testable import Swiss_News_Watch_App

final class ModelTests: XCTestCase {
    func testNewsSourceInitialization() {
        let source = NewsSource(id: "test", name: "Test Source", logoName: "test_logo", order: 1)
        XCTAssertEqual(source.id, "test")
        XCTAssertEqual(source.name, "Test Source")
        XCTAssertEqual(source.order, 1)
    }
    
    func testNewsCategoryInitialization() {
        let category = NewsCategory(
            id: "test_news_all",
            title: "Test News",
            feedURL: "https://test.com/feed",
            group: .news,
            sourceId: "test"
        )
        XCTAssertEqual(category.id, "test_news_all")
        XCTAssertEqual(category.group, .news)
    }
    
    func testEveryDefaultCategoryResolvesAgainstAvailable() {
        let availableIds = Set(NewsCategory.available.map(\.id))
        let dangling = NewsCategory.defaultCategories.subtracting(availableIds)

        XCTAssertTrue(
            dangling.isEmpty,
            "defaultCategories references ids that do not exist in available: \(dangling.sorted())"
        )
    }

    func testCategoryIdsAreUnique() {
        let ids = NewsCategory.available.map(\.id)
        let duplicates = Dictionary(grouping: ids, by: { $0 }).filter { $0.value.count > 1 }.keys

        XCTAssertTrue(duplicates.isEmpty, "Duplicate category ids: \(duplicates.sorted())")
    }

    func testEveryCategoryHasAValidFeedURL() {
        for category in NewsCategory.available {
            XCTAssertNotNil(URL(string: category.feedURL), "\(category.id) has an unparseable feedURL")
            XCTAssertFalse(
                category.feedURL.dropFirst("https://".count).contains("//"),
                "\(category.id) has a doubled slash in its path: \(category.feedURL)"
            )
        }
    }

    /// The beta host was switched off, which broke every 20 Minuten feed.
    func testNoCategoryUsesABetaHost() {
        let beta = NewsCategory.available.filter { URL(string: $0.feedURL)?.host()?.contains("beta") == true }

        XCTAssertTrue(beta.isEmpty, "Feeds on a beta host: \(beta.map(\.id))")
    }

    func testSettingsDefaultValues() {
        // UI tests on the same simulator leave their time filter behind.
        UserDefaults.standard.removeObject(forKey: Constants.UserDefaults.cutoffHoursKey)
        let settings = Settings()
        XCTAssertEqual(settings.cutoffHours, 48.0)
        XCTAssertFalse(settings.selectedCategories.isEmpty)
        XCTAssertFalse(settings.selectedSources.isEmpty)
    }
} 
