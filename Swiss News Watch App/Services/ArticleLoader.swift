import Foundation

/// Gets article texts: from disk when saved, otherwise from the publisher.
final class ArticleLoader: Sendable {
    /// Pages beyond this are not worth parsing on a watch.
    private static let maxPageBytes = 5_000_000

    let store: ArticleStore
    private let session: URLSession

    init(session: URLSession? = nil, store: ArticleStore = ArticleStore()) {
        self.session = session ?? AppURLSession.default
        self.store = store
    }

    func savedArticle(for link: String) async -> (article: ArticleText, savedAt: Date)? {
        await store.load(link)
    }

    /// Downloads the article page and saves its text.
    /// - Parameter isPrefetch: whether nobody is waiting for it. Such requests
    ///   yield to others and are not made in Low Data Mode.
    func download(_ link: String, isPrefetch: Bool = false) async throws -> ArticleText {
        guard let url = URL(string: link) else { throw URLError(.badURL) }

        var request = URLRequest(url: url)
        request.timeoutInterval = isPrefetch
            ? Constants.Network.timeoutInterval
            : Constants.Network.interactiveTimeoutInterval
        request.setValue("Mozilla/5.0 (watchOS) SwissNewsApp/1.0", forHTTPHeaderField: "User-Agent")
        if isPrefetch {
            request.allowsConstrainedNetworkAccess = false
        }

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard data.count <= Self.maxPageBytes else { throw URLError(.dataLengthExceedsMaximum) }
        guard let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw URLError(.cannotDecodeContentData)
        }

        let article = try ArticleExtractor.extract(html: html, url: url)
        await store.save(article, for: link)
        return article
    }
}
