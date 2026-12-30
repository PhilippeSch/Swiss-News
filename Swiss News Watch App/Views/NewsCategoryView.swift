import SwiftUI

struct NewsCategoryView: View {
    let title: String
    let headlines: [Headline]
    /// Names each article's source, for lists that mix several.
    var showsSource = false
    /// Lists unread articles before read ones.
    var showsUnreadFirst = false
    @ObservedObject var readArticlesManager: ReadArticlesManager
    let articleLoader: ArticleLoader
    @State private var isViewingArticle = false
    @State private var viewedArticles: Set<String> = []
    /// What was read when the list last came on screen. The order follows this
    /// and not the live state: moving a row while its article opens would close
    /// the article again.
    @State private var readLinksOnAppear: Set<String>?

    private var orderedHeadlines: [Headline] {
        guard showsUnreadFirst else { return headlines }
        return Headline.unreadFirst(headlines, readLinks: readLinksOnAppear ?? readArticlesManager.readArticles)
    }
    
    var body: some View {
        ScrollView {
            if headlines.isEmpty {
                EmptyStateView()
            } else {
                ArticleListView(
                    headlines: orderedHeadlines,
                    showsSource: showsSource,
                    readArticlesManager: readArticlesManager,
                    articleLoader: articleLoader,
                    isViewingArticle: $isViewingArticle,
                    viewedArticles: $viewedArticles
                )
                .accessibilityIdentifier("articleList")
            }
        }
        .navigationTitle(title)
        .accessibilityIdentifier("newsCategoryView")
        .onAppear {
            isViewingArticle = false
            viewedArticles.removeAll()
            withAnimation {
                readLinksOnAppear = readArticlesManager.readArticles
            }
        }
        .onDisappear {
            // Only mark articles as read when leaving the view if not going to read an article
            if !isViewingArticle {
                readArticlesManager.markAsViewed(viewedArticles)
            }
        }
    }
}

private struct EmptyStateView: View {
    var body: some View {
        VStack {
            Spacer()
            Text("Aktuell keine Artikel verfügbar")
                .font(.headline)
                .foregroundColor(.gray)
                .padding()
            Spacer()
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
}

private struct ArticleListView: View {
    let headlines: [Headline]
    let showsSource: Bool
    @ObservedObject var readArticlesManager: ReadArticlesManager
    let articleLoader: ArticleLoader
    @Binding var isViewingArticle: Bool
    @Binding var viewedArticles: Set<String>
    
    var body: some View {
        LazyVStack(spacing: 12) {
            ForEach(headlines) { headline in
                let item = headline.item
                ArticleRowView(
                    item: item,
                    source: showsSource ? NewsSource.byId[headline.sourceId] : nil,
                    readArticlesManager: readArticlesManager,
                    articleLoader: articleLoader,
                    isViewingArticle: $isViewingArticle
                )
                .accessibilityIdentifier("articleRow_\(item.guid)")
                .onAppear {
                    viewedArticles.insert(item.link)
                }
            }
        }
        .padding(.vertical)
        .accessibilityIdentifier("articleListContent")
    }
}

private struct ArticleRowView: View {
    let item: NewsItem
    let source: NewsSource?
    @ObservedObject var readArticlesManager: ReadArticlesManager
    let articleLoader: ArticleLoader
    @Binding var isViewingArticle: Bool
    
    /// Fits a normal summary. Le Temps and Swissinfo send up to whole articles
    /// instead, which would push the next headline many screens down.
    private static let maxSummaryLines = 8

    /// Shared across rows — a stored property would allocate a formatter every
    /// time the row struct is rebuilt during scrolling.
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yy\nHH:mm"
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let source {
                HStack(spacing: 4) {
                    SourceBadgeView(sourceId: source.id, size: 20)
                    Text(verbatim: source.name)
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
            }
            
            Text(item.title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(readArticlesManager.isRead(item.link) ? Constants.UI.readArticleOpacity : 1)
            
            if let imageUrl = item.imageUrl {
                ArticleImageView(imageUrl: imageUrl)
            }
            
            Text(item.cleanDescription)
                .font(.body)
                .lineLimit(Self.maxSummaryLines)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(readArticlesManager.isRead(item.link) ? Constants.UI.readArticleOpacity : 1)
            
            HStack {
                Text(Self.dateFormatter.string(from: item.pubDate))
                    .font(.caption)
                    .foregroundColor(.gray)
                
                Spacer()
                
                ReadButton(
                    item: item,
                    readArticlesManager: readArticlesManager,
                    articleLoader: articleLoader,
                    isViewingArticle: $isViewingArticle
                )
            }
        }
        .padding()
        .background(Color(white: 0.3, opacity: 0.4))
        .cornerRadius(12)
        .padding(.horizontal)
    }
}

/// Replaces AsyncImage, which downloads full-resolution press photos and does
/// not keep decoded images across view reloads, so images re-download on scroll.
private struct ArticleImageView: View {
    let imageUrl: URL

    private struct LoadTrigger: Equatable {
        let url: URL
        let isOffline: Bool
    }

    @State private var image: UIImage?
    @State private var didFail = false
    /// Without a connection there is nothing to wait for, and a placeholder
    /// would only take up space.
    @State private var isUnavailable = false
    @Environment(\.isOffline) private var isOffline
    @Environment(\.checkConnection) private var checkConnection

    var body: some View {
        content
            .task(id: LoadTrigger(url: imageUrl, isOffline: isOffline)) {
                await load()
            }
    }

    @ViewBuilder
    private var content: some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxHeight: 200)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else if isOffline || isUnavailable {
            Color.clear.frame(height: 0)
        } else if didFail {
            Image(systemName: "photo")
                .imageScale(.large)
                .foregroundColor(.gray)
        } else {
            ProgressView()
        }
    }

    private func load() async {
        let key = ArticleImageLoader.cacheKey(for: imageUrl)

        if let cached = ImageCache.shared.image(forKey: key) {
            image = cached
            return
        }

        isUnavailable = false
        let url = imageUrl
        if let saved = await Task.detached(operation: { ArticleImageLoader.saved(url) }).value {
            ImageCache.shared.insert(saved, forKey: key)
            image = saved
            return
        }
        guard !isOffline, !Task.isCancelled else { return }

        do {
            let loaded = try await ArticleImageLoader.load(imageUrl)
            guard !Task.isCancelled else { return }
            ImageCache.shared.insert(loaded, forKey: key)
            image = loaded
        } catch ArticleImageLoader.LoadError.noConnection {
            guard !Task.isCancelled else { return }
            isUnavailable = true
            checkConnection()
        } catch {
            guard !Task.isCancelled else { return }
            didFail = true
        }
    }
}

private struct ReadButton: View {
    let item: NewsItem
    @ObservedObject var readArticlesManager: ReadArticlesManager
    let articleLoader: ArticleLoader
    @Binding var isViewingArticle: Bool
    
    var body: some View {
        NavigationLink {
            ArticleView(item: item, loader: articleLoader)
        } label: {
            Text("Lesen")
                .font(.system(size: 14))
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(Color.accentColor)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        // No identifier here: ArticleRowView's articleRow_<guid> identifier
        // propagates onto every child element and would override it. UI tests
        // match this button by its "Lesen" label instead.
        .simultaneousGesture(TapGesture().onEnded {
            isViewingArticle = true
            readArticlesManager.markAsViewed(item.link)
        })
    }
}

#Preview {
    NavigationStack {
        NewsCategoryView(
            title: "News",
            headlines: [
                NewsItem(
                    title: "Bundesrat beschliesst neue Massnahmen",
                    description: "Die Landesregierung hat an ihrer Sitzung weitreichende Entscheide gefällt und informiert die Öffentlichkeit.",
                    pubDate: Date().addingTimeInterval(-3600),
                    link: "https://example.com/1",
                    guid: "preview-1"
                ),
                NewsItem(
                    title: "SCB gewinnt das Spitzenspiel",
                    description: "In einer umkämpften Partie setzte sich der SC Bern im Penaltyschiessen durch.",
                    pubDate: Date().addingTimeInterval(-7200),
                    link: "https://example.com/2",
                    guid: "preview-2"
                )
            ].map { Headline(item: $0, sourceId: "srf") },
            showsSource: true,
            readArticlesManager: ReadArticlesManager(),
            articleLoader: ArticleLoader()
        )
    }
}
