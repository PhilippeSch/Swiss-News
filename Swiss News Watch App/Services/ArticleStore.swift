import CryptoKit
import Foundation

/// Article texts on disk, one small file each, so they can be read offline.
///
/// An actor so the disk I/O stays off the main actor.
actor ArticleStore {
    private struct SavedArticle: Codable {
        let article: ArticleText
        let savedAt: Date
    }

    private let directory: URL
    /// Names of the files on disk, to answer "is it saved?" without touching it.
    private lazy var savedNames: Set<String> = {
        Set((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [])
    }()

    init(directory: URL? = nil) {
        self.directory = directory
            ?? URL.applicationSupportDirectory.appending(path: "articles", directoryHint: .isDirectory)
    }

    func load(_ link: String) -> (article: ArticleText, savedAt: Date)? {
        guard let data = try? Data(contentsOf: fileURL(for: link)),
              let saved = try? JSONDecoder().decode(SavedArticle.self, from: data) else { return nil }
        return (saved.article, saved.savedAt)
    }

    func save(_ article: ArticleText, for link: String, at date: Date = Date()) {
        guard let data = try? JSONEncoder().encode(SavedArticle(article: article, savedAt: date)) else { return }
        createDirectoryIfNeeded()
        if (try? data.write(to: fileURL(for: link), options: .atomic)) != nil {
            savedNames.insert(Self.fileName(for: link))
        }
    }

    /// The links that have no saved text yet, in the given order.
    func missing(from links: [String]) -> [String] {
        links.filter { !savedNames.contains(Self.fileName(for: $0)) }
    }

    /// Deletes every text that no listed article refers to any more.
    func removeAll(except links: [String]) {
        let kept = Set(links.map(Self.fileName))
        for name in savedNames.subtracting(kept) {
            try? FileManager.default.removeItem(at: directory.appending(path: name))
            savedNames.remove(name)
        }
    }

    private func createDirectoryIfNeeded() {
        guard !FileManager.default.fileExists(atPath: directory.path) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Everything in here can be downloaded again.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var url = directory
        try? url.setResourceValues(values)
    }

    private func fileURL(for link: String) -> URL {
        directory.appending(path: Self.fileName(for: link))
    }

    private static func fileName(for link: String) -> String {
        SHA256.hash(data: Data(link.utf8)).map { String(format: "%02x", $0) }.joined() + ".json"
    }
}
