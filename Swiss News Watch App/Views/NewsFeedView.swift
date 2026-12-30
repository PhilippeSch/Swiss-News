import SwiftUI

struct NewsFeedView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var rssParser: RSSFeedParser
    @ObservedObject var readArticlesManager: ReadArticlesManager

    var body: some View {
        let categoriesByGroup = Dictionary(grouping: settings.activeCategories, by: \.group)

        AllHeadlinesRow(
            unreadCount: rssParser.headlines.filter { !readArticlesManager.isRead($0.item.link) }.count
        )

        ForEach(settings.categoryOrder) { group in
            if let categories = categoriesByGroup[group] {
                Section(header: Text(group.title)
                    .font(.subheadline)
                    .foregroundColor(.gray)
                    .padding(.top, -5)
                ) {
                    ForEach(categories) { category in
                        CategoryRowView(
                            category: category,
                            newsItems: rssParser.items(for: category.id),
                            readArticlesManager: readArticlesManager,
                            rssParser: rssParser
                        )
                    }
                }
            }
        }
    }
}

private struct AllHeadlinesRow: View {
    let unreadCount: Int

    var body: some View {
        NavigationLink(value: HomeRoute.allHeadlines) {
            HStack {
                Image(systemName: "newspaper.fill")
                    .foregroundColor(.accentColor)
                Text("Alle Schlagzeilen")
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(Constants.UI.minimumScale)
                Spacer()
                Text("\(unreadCount)")
                    .font(.caption2)
                    .foregroundColor(.gray)
            }
        }
        .accessibilityIdentifier("allHeadlinesRow")
    }
}
