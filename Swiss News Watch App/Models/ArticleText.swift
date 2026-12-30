import Foundation

/// The readable text of an article page, as shown and as saved for offline use.
struct ArticleText: Codable, Equatable, Sendable {
    /// Paragraphs separated by blank lines. Empty when everything is paywalled.
    let text: String
    let subtitles: Set<String>
    /// Only the free part of a subscriber article could be read.
    let isPaywalled: Bool
}
