import WatchKit
import XCTest
@testable import Swiss_News_Watch_App

final class SourceSelectionTests: XCTestCase {
    private let suiteKeys = [
        Constants.UserDefaults.selectedSourcesKey,
        Constants.UserDefaults.selectedCategoriesKey,
        Constants.UserDefaults.selectedCategoriesInitializedKey,
        Constants.UserDefaults.cutoffHoursKey
    ]

    override func setUp() {
        super.setUp()
        suiteKeys.forEach(UserDefaults.standard.removeObject)
    }

    override func tearDown() {
        suiteKeys.forEach(UserDefaults.standard.removeObject)
        super.tearDown()
    }

    // MARK: - Catalogue

    func testNZZLeadsTheGermanSources() {
        XCTAssertEqual(NewsSource.available.first?.id, "nzz")
        XCTAssertEqual(NewsCategory.available.first?.sourceId, "nzz")
        XCTAssertEqual(NewsSource.available.map(\.order), Array(1...NewsSource.available.count))

        let sections = SourceSection.sections(for: Set(NewsLanguage.allCases))
        XCTAssertEqual(sections.first?.title, "Deutsch")
        XCTAssertEqual(sections.first?.sources.prefix(2).map(\.id), ["nzz", "srf"])
    }

    func testEverySourceIsComplete() {
        for source in NewsSource.available {
            XCTAssertNotNil(UIImage(named: source.logoName), "\(source.id) has no logo")
            XCTAssertFalse(
                NewsCategory.defaultCategories(forSources: [source.id]).isEmpty,
                "\(source.id) would start empty"
            )
        }
        let known = Set(NewsSource.available.map(\.id))
        XCTAssertTrue(NewsLanguage.allCases.allSatisfy { $0.defaultSources.isSubset(of: known) })
    }

    func testEverySourceIsOfferedExactlyOnce() {
        let offered = SourceSection.sections(for: Set(NewsLanguage.allCases)).flatMap(\.sources).map(\.id)
        XCTAssertEqual(offered.sorted(), NewsSource.available.map(\.id).sorted())
    }

    // MARK: - Welcome screen

    func testPreferredLanguage() {
        XCTAssertEqual(NewsLanguage.preferred(from: ["fr-CH", "de-CH"]), .french)
        XCTAssertEqual(NewsLanguage.preferred(from: ["rm-CH"]), .german, "No Romansh source yet")
        XCTAssertEqual(NewsLanguage.preferred(from: []), .german)
    }

    func testDefaultsPerLanguage() {
        XCTAssertEqual(SourceSelection(language: .german).sources, ["nzz", "srf"])
        XCTAssertEqual(SourceSelection(language: .french).sources, ["rts", "letemps"])
    }

    func testTogglingALanguageAddsAndRemovesItsSources() {
        var selection = SourceSelection(language: .german)
        selection.toggle(.italian)
        XCTAssertEqual(selection.sources, ["nzz", "srf", "rsi", "tio"])

        selection.toggle(.german)
        XCTAssertEqual(selection.sources, ["rsi", "tio"])
    }

    // MARK: - Settings

    func testFreshInstallStartsWithNZZAndSRF() {
        let settings = Settings()
        XCTAssertEqual(settings.selectedSources, ["nzz", "srf"])
        XCTAssertEqual(Set(settings.activeCategories.map(\.sourceId)), ["nzz", "srf"])
    }

    func testApplyingSourcesKeepsEarlierCategoryChoices() {
        let settings = Settings()
        settings.selectedSources = ["srf"]
        settings.selectedCategories = ["srf_culture_all"]

        settings.apply(sources: ["srf", "blick"])

        XCTAssertEqual(settings.selectedCategories, ["srf_culture_all", "blick_news_all"])
        XCTAssertEqual(settings.activeCategories.map(\.id), ["srf_culture_all", "blick_news_all"])
    }

    func testNoTimeLimitSurvivesARelaunch() {
        Settings().cutoffHours = 0
        XCTAssertEqual(Settings().cutoffHours, 0)
    }

    func testNZZStartsWithItsTopStoriesOnly() {
        XCTAssertEqual(NewsCategory.defaultCategories(forSources: ["nzz"]), ["nzz_news_top"])
    }

    // MARK: - Merged list

    func testReadHeadlinesMoveBelowUnreadOnesInTheSameOrder() {
        let headlines = ["a", "b", "c", "d"].map {
            Headline(item: NewsItem(title: $0, description: "", pubDate: Date(), link: $0, guid: $0), sourceId: "srf")
        }

        XCTAssertEqual(Headline.unreadFirst(headlines, readLinks: ["a", "c"]).map(\.item.link), ["b", "d", "a", "c"])
        XCTAssertEqual(Headline.unreadFirst(headlines, readLinks: []), headlines)
    }

    func testMergedHeadlinesAreSortedAndFreeOfRepeats() {
        func item(_ title: String, _ link: String, _ age: Double) -> NewsItem {
            NewsItem(title: title, description: "", pubDate: Date(timeIntervalSince1970: 1000 - age), link: link, guid: link)
        }
        let merged = Headline.merged([
            (sourceId: "tagi", items: [item("Alt", "t/1", 50), item("Geteilt", "t/2", 20)]),
            (sourceId: "bund", items: [item("GETEILT", "b/2", 20), item("Neu", "b/3", 1), item("Alt neu betitelt", "t/1", 5)])
        ], limit: 10)

        XCTAssertEqual(merged.map(\.item.title), ["Neu", "Geteilt", "Alt"])
        XCTAssertEqual(merged.map(\.sourceId), ["bund", "tagi", "tagi"])
    }
}
