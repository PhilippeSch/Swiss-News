import Foundation

/// An article together with the source it came from.
struct Headline: Identifiable, Equatable, Sendable {
    let item: NewsItem
    let sourceId: String

    var id: String { "\(sourceId)|\(item.id)" }

    /// Moves read articles below the unread ones; both keep their order.
    static func unreadFirst(_ headlines: [Headline], readLinks: Set<String>) -> [Headline] {
        headlines.filter { !readLinks.contains($0.item.link) } + headlines.filter { readLinks.contains($0.item.link) }
    }

    /// Merges the articles of several categories into one list, newest first.
    ///
    /// The same article appears in several categories, and sister papers such
    /// as Der Bund and Tages-Anzeiger share stories, so both the address and
    /// the title are used to drop repeats. The first category wins.
    static func merged(_ categories: [(sourceId: String, items: [NewsItem])], limit: Int) -> [Headline] {
        var seenLinks: Set<String> = []
        var seenTitles: Set<String> = []
        var headlines: [Headline] = []

        for category in categories {
            for item in category.items {
                let isNewLink = seenLinks.insert(item.link).inserted
                let isNewTitle = seenTitles.insert(item.title.lowercased()).inserted
                if isNewLink && isNewTitle {
                    headlines.append(Headline(item: item, sourceId: category.sourceId))
                }
            }
        }
        return Array(headlines.sorted { $0.item.pubDate > $1.item.pubDate }.prefix(limit))
    }
}
