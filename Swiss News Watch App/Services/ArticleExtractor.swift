import Foundation
import SwiftSoup

/// Pulls the readable text out of a publisher's article page.
enum ArticleExtractor {
    enum ExtractionError: Error {
        case noText
    }

    /// Containers for sites the generic lookup gets wrong. Matched by host suffix.
    private static let containersByHost: [String: String] = [
        "swissinfo.ch": "div.article-main",
        "watson.ch": "article.watson-story__content",
        "tio.ch": "div.block_html",
        "laregione.ch": "div.block_html",
        "cash.ch": "div.text-paragraph"
    ]

    /// Tried in order for every other site, most specific first.
    private static let genericContainers = [
        "section.articlepage__article-content",
        "div.article-content",
        "article",
        ".article__body"
    ]

    /// Page furniture that sits inside article containers.
    private static let clutter = [
        "nav, footer, aside, form, figure, script, style, noscript",
        ".teaser-wide-card, .comment-disabled-notice, .author, [class*=article-translations]",
        // Swissinfo: voice selection, link lists, notices about the publisher.
        ".read-aloud, .links-list, .preferred-on-google, .jti-certification",
        // RSI: age of the article and photo credits.
        ".infobarElement"
    ].joined(separator: ", ")

    /// Lines publishers append to their articles, matched by how they start.
    private static let boilerplate = [
        "Noch keine Kommentare",
        "Weitere Newsletter", "Autres newsletters",
        "+Get the most important news", "+ Get the most important news",
        "Fehler gefunden?", "Vous avez trouvé une erreur",
        "-30% sur tous les abonnements",
        "Mehr Swissinfo-Artikel in Ihren Google",
        "In Übereinstimmung mit den JTI-Standards", "Einblick: SWI swissinfo.ch",
        "In compliance with the JTI standards", "More: SWI swissinfo.ch",
        "En conformité avec les normes du JTI", "Plus: SWI swissinfo.ch",
        "In conformità con gli standard di JTI", "Altri sviluppi: SWI swissinfo.ch",
        "Suivez l’actualité en continu sur notre application"
    ]

    /// A container with less text than this is likely a teaser, not the article.
    private static let plausibleLength = 200

    /// Publishers mark subscriber articles in their metadata, but some still
    /// deliver the full text. Only a short text counts as cut off.
    private static let paywalledLengthLimit = 1000
    private static let paywallMarker = try! NSRegularExpression(
        pattern: "\"isAccessibleForFree\"\\s*:\\s*\"?false",
        options: .caseInsensitive
    )

    static func extract(html: String, url: URL) throws -> ArticleText {
        let isMarkedPaywalled = paywallMarker.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)) != nil
        let document = try SwiftSoup.parse(html)
        let host = url.host()?.lowercased() ?? ""

        var paragraphs: [Paragraph] = []
        if host.hasSuffix("nzz.ch") {
            paragraphs = try nzzParagraphs(in: document)
        }
        if paragraphs.isEmpty {
            try document.select(clutter).remove()
            if let container = containersByHost.first(where: { host == $0.key || host.hasSuffix("." + $0.key) })?.value {
                paragraphs = try self.paragraphs(in: document.select(container))
            } else {
                paragraphs = try bestGenericParagraphs(in: document)
            }
        }

        let text = paragraphs.map(\.text).joined(separator: "\n\n")
        let isPaywalled = isMarkedPaywalled && text.count < paywalledLengthLimit
        guard !text.isEmpty || isPaywalled else { throw ExtractionError.noText }

        return ArticleText(
            text: text,
            subtitles: Set(paragraphs.filter(\.isSubtitle).map(\.text)),
            isPaywalled: isPaywalled
        )
    }

    // MARK: - Helpers

    private struct Paragraph {
        let text: String
        var isSubtitle = false
    }

    /// NZZ tags its paragraphs and subtitles explicitly.
    private static func nzzParagraphs(in document: Document) throws -> [Paragraph] {
        try document.select("[componenttype='p'], [componenttype='subtitle']").compactMap { element in
            let text = try element.text()
            guard !text.isEmpty else { return nil }
            return Paragraph(text: text, isSubtitle: try element.attr("componenttype") == "subtitle")
        }
    }

    private static func bestGenericParagraphs(in document: Document) throws -> [Paragraph] {
        var best: [Paragraph] = []
        var bestLength = 0

        for selector in genericContainers {
            // Teasers may use the same element, so take the fullest one.
            for element in try document.select(selector) {
                let candidate = try paragraphs(in: Elements([element]))
                let length = candidate.reduce(0) { $0 + $1.text.count }
                if length > bestLength {
                    best = candidate
                    bestLength = length
                }
            }
            if bestLength >= plausibleLength { break }
        }
        return best
    }

    /// Paragraphs and list items in reading order.
    private static func paragraphs(in containers: Elements) throws -> [Paragraph] {
        var result: [Paragraph] = []
        for element in try containers.select("p, li") {
            let text = try element.text()
            guard !text.isEmpty, text != result.last?.text,
                  !boilerplate.contains(where: text.hasPrefix) else { continue }

            if element.tagName() == "li" {
                // Text in nested elements is picked up on its own, and an item
                // that is nothing but a link leads to another article.
                // `select` includes the element itself.
                guard try element.select("p, li").count == 1,
                      try element.select("a").text() != text else { continue }
                result.append(Paragraph(text: "• \(text)"))
            } else {
                result.append(Paragraph(text: text))
            }
        }
        return result
    }
}
