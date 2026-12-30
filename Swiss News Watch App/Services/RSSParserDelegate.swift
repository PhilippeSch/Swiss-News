import Foundation

/// Reads RSS 2.0 items and, for publishers such as Watson, Atom entries.
final class RSSParserDelegate: NSObject, XMLParserDelegate, @unchecked Sendable {
    private var currentElement = ""
    private var currentTitle = ""
    private var currentDescription = ""
    private var currentPubDate = ""
    private var currentLink = ""
    private var currentGuid = ""
    private var currentUpdated = ""
    private var currentSummary = ""
    private var currentContent = ""
    private var currentEnclosureUrl = ""
    private var currentMediaThumbnail = ""
    private var currentMediaContent = ""
    private var parsingItem = false
    
    var newsItems: [NewsItem] = []
    
    private static let itemElements: Set<String> = ["item", "entry"]

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        if Self.itemElements.contains(elementName) {
            currentTitle = ""
            currentDescription = ""
            currentLink = ""
            currentPubDate = ""
            currentGuid = ""
            currentUpdated = ""
            currentSummary = ""
            currentContent = ""
            currentEnclosureUrl = ""
            currentMediaThumbnail = ""
            currentMediaContent = ""
            parsingItem = true
        } else if elementName == "enclosure" {
            currentEnclosureUrl = attributeDict["url"] ?? ""
        } else if elementName == "media:thumbnail" {
            currentMediaThumbnail = attributeDict["url"] ?? ""
        } else if elementName == "media:content" {
            if let url = attributeDict["url"],
               attributeDict["type"]?.starts(with: "image/") == true || attributeDict["medium"] == "image" {
                currentMediaContent = url
            }
        } else if elementName == "link", parsingItem, let href = attributeDict["href"],
                  attributeDict["rel"] ?? "alternate" == "alternate" {
            // Atom carries the address in an attribute instead of the text.
            currentLink = href
        }
        currentElement = elementName
    }
    
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if parsingItem {
            switch currentElement {
            case "title": currentTitle += string
            case "description": currentDescription += string
            case "summary": currentSummary += string
            case "content", "content:encoded": currentContent += string
            case "pubDate", "published": currentPubDate += string
            case "updated": currentUpdated += string
            case "link": currentLink += string
            case "guid", "id": currentGuid += string
            default: break
            }
        }
    }
    
    /// RFC-822 dates as used by most feeds we consume. Reused across items —
    /// `DateFormatter` is expensive to create and parsing runs on a single
    /// thread per `XMLParser` run.
    private static let pubDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        return formatter
    }()

    /// 24 heures publishes ISO 8601 dates instead, with milliseconds.
    private static func parsePubDate(_ string: String) -> Date? {
        pubDateFormatter.date(from: string)
            ?? (try? Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
            ?? (try? Date(string, strategy: .iso8601))
    }

    private static let imageTagRegex = try! NSRegularExpression(pattern: "<img[^>]+src=\"([^\"]+)\"")

    private func extractImageFromDescription(_ description: String) -> String? {
        let range = NSRange(description.startIndex..., in: description)
        guard let match = Self.imageTagRegex.firstMatch(in: description, range: range),
              let matchRange = Range(match.range(at: 1), in: description) else {
            return nil
        }
        return String(description[matchRange])
    }

    /// First image reference found for the current item, in order of preference.
    private var currentImageUrl: URL? {
        let candidate = extractImageFromDescription(currentDescription)
            ?? [currentMediaContent, currentMediaThumbnail, currentEnclosureUrl].first { !$0.isEmpty }
            ?? extractImageFromDescription(currentContent)
        return candidate.flatMap(URL.init(string:))
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if Self.itemElements.contains(elementName) {
            parsingItem = false

            // The 20 Minuten feeds occasionally carry a broken entry without a
            // title, linking to /undefined. There is nothing to show for it.
            let title = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return }

            let published = [currentPubDate, currentUpdated]
                .lazy
                .compactMap { Self.parsePubDate($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
                .first
            let description = [currentDescription, currentSummary]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty }
            let link = currentLink.trimmingCharacters(in: .whitespacesAndNewlines)
            let guid = currentGuid.trimmingCharacters(in: .whitespacesAndNewlines)

            let newsItem = NewsItem(
                title: title,
                description: description ?? "",
                pubDate: published ?? Date(),
                link: link,
                // Lists need a stable identity even when a feed omits it.
                guid: guid.isEmpty ? link : guid,
                imageUrl: currentImageUrl
            )
            newsItems.append(newsItem)
        }
    }
} 