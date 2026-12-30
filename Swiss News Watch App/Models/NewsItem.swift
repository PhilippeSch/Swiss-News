import Foundation
import SwiftSoup

struct NewsItem: Identifiable, Equatable, Sendable, Codable {
    let title: String
    let description: String
    /// HTML stripped, entities decoded and whitespace collapsed, derived once at init.
    let cleanDescription: String
    let pubDate: Date
    let link: String
    let guid: String
    /// Article image, already normalised for watchOS. Derived once at init.
    let imageUrl: URL?

    var id: String { guid }

    init(title: String, description: String, pubDate: Date, link: String, guid: String, imageUrl: URL? = nil) {
        self.title = title
        self.description = description
        self.cleanDescription = Self.stripHTML(from: description)
        self.pubDate = pubDate
        self.link = link
        self.guid = guid
        self.imageUrl = imageUrl
    }

    /// Tags that separate text, unlike inline ones such as `<b>`.
    private static let blockTagRegex = try! NSRegularExpression(
        pattern: "</?(?:p|br|div|li|ul|ol|h[1-6]|blockquote|figure|figcaption|table|tr|td|section|article)\\b[^>]*>",
        options: .caseInsensitive
    )
    private static let htmlTagRegex = try! NSRegularExpression(pattern: "<[^>]+>")
    private static let whitespaceRegex = try! NSRegularExpression(pattern: "\\s+")

    /// Removes HTML markup, decodes entities such as `&nbsp;` and collapses runs
    /// of whitespace into single spaces.
    static func stripHTML(from description: String) -> String {
        // Paragraphs often follow each other without a space in between.
        let separated = blockTagRegex.stringByReplacingMatches(
            in: description,
            range: NSRange(description.startIndex..., in: description),
            withTemplate: " "
        )
        let withoutTags = htmlTagRegex.stringByReplacingMatches(
            in: separated,
            range: NSRange(separated.startIndex..., in: separated),
            withTemplate: ""
        )
        // Le Temps escapes some entities twice (`&amp;nbsp;`), hence two passes.
        let decoded = (0..<2).reduce(withoutTags) { text, _ in (try? Entities.unescape(text)) ?? text }
        let collapsed = whitespaceRegex.stringByReplacingMatches(
            in: decoded,
            range: NSRange(decoded.startIndex..., in: decoded),
            withTemplate: " "
        )
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func == (lhs: NewsItem, rhs: NewsItem) -> Bool {
        lhs.guid == rhs.guid &&
        lhs.title == rhs.title &&
        lhs.description == rhs.description &&
        lhs.pubDate == rhs.pubDate &&
        lhs.imageUrl == rhs.imageUrl
    }
}
