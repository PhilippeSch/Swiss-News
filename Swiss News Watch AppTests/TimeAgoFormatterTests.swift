import XCTest
@testable import Swiss_News_Watch_App

final class TimeAgoFormatterTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_750_000_000)

    private func text(minutesAgo minutes: Int) -> String {
        timeAgoText(from: now.addingTimeInterval(TimeInterval(-minutes * 60)), relativeTo: now)
    }

    func testUsesTheLargestUnit() {
        // The number is language independent, unlike the rest of the text.
        XCTAssertTrue(text(minutesAgo: 5).contains("5"))
        XCTAssertTrue(text(minutesAgo: 2 * 60 + 5).contains("2"), text(minutesAgo: 2 * 60 + 5))
        XCTAssertTrue(text(minutesAgo: 3 * 24 * 60 + 5).contains("3"), text(minutesAgo: 3 * 24 * 60 + 5))
    }

    func testFullHoursAreNotJustNow() {
        XCTAssertNotEqual(text(minutesAgo: 60), text(minutesAgo: 0))
        XCTAssertNotEqual(text(minutesAgo: 24 * 60), text(minutesAgo: 0))
    }
}
