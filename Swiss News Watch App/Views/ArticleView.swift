import SwiftUI

struct ArticleView: View {
    let item: NewsItem
    let loader: ArticleLoader
    @State private var article: ArticleText?
    @State private var isLoading = true
    @State private var didFail = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isOffline) private var isOffline
    @Environment(\.checkConnection) private var checkConnection

    /// A saved text older than this is updated behind the scenes, since live
    /// coverage keeps changing.
    private static let maxSavedAge: TimeInterval = 30 * 60

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(item.title)
                    .font(.headline)
                    .padding(.bottom, 4)

                if let article {
                    HyphenatedTextView(
                        // Some publishers send nothing at all without a subscription.
                        text: article.text.isEmpty ? item.cleanDescription : article.text,
                        subtitles: article.subtitles
                    )
                    .padding(.horizontal, 4)

                    if article.isPaywalled {
                        note("Der ganze Artikel ist nur mit Abo lesbar.", systemImage: "lock.fill")
                    }
                } else if isLoading {
                    ProgressView(String(localized: "Wird aktualisiert..."))
                        .frame(maxWidth: .infinity, alignment: .center)
                } else if didFail {
                    HyphenatedTextView(text: item.cleanDescription, subtitles: [])
                        .padding(.horizontal, 4)
                    if isOffline {
                        note("Keine Verbindung. Dieser Artikel ist noch nicht gespeichert.", systemImage: "wifi.slash")
                    } else {
                        note("Der Artikeltext konnte nicht geladen werden.", systemImage: "exclamationmark.triangle")
                    }
                }

                if !isLoading {
                    Button(String(localized: "Zurück")) {
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)
                    .padding(.top)
                }
            }
            .padding()
        }
        .accessibilityIdentifier("articleDetailView")
        .navigationTitle(String(localized: "Artikel"))
        // Also loads the text as soon as the connection is back.
        .task(id: isOffline) {
            await load()
        }
    }

    private func note(_ text: LocalizedStringKey, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption2)
            .foregroundColor(.gray)
    }

    private func load() async {
        let saved = await loader.savedArticle(for: item.link)
        if let saved {
            article = saved.article
            isLoading = false
            guard Date().timeIntervalSince(saved.savedAt) > Self.maxSavedAge else { return }
        }

        guard !isOffline else {
            didFail = article == nil
            isLoading = false
            // Only an article that is missing is worth looking for a connection.
            if didFail { checkConnection() }
            return
        }

        isLoading = article == nil
        do {
            article = try await loader.download(item.link)
        } catch {
            guard !Task.isCancelled else { return }
            didFail = article == nil
            if (error as? URLError)?.isConnectionFailure == true { checkConnection() }
        }
        isLoading = false
    }
}
