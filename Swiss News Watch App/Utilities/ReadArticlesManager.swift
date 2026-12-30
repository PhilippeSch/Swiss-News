import Foundation

class ReadArticlesManager: ObservableObject {
    @Published private(set) var readArticles: Set<String>

    /// Oldest first, so the list can be trimmed instead of growing forever.
    private var history: [String]
    private let maxHistory: Int
    private let defaults = UserDefaults.standard
    private let readArticlesKey = Constants.UserDefaults.readArticlesKey

    init(maxHistory: Int = 5000) {
        self.maxHistory = maxHistory
        if let data = defaults.data(forKey: readArticlesKey),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            history = decoded
        } else {
            history = []
        }
        readArticles = Set(history)
    }

    func markAsViewed(_ articleLink: String) {
        markAsViewed([articleLink])
    }

    func markAsViewed(_ articleLinks: some Sequence<String>) {
        var updated = readArticles
        let added = articleLinks.filter { updated.insert($0).inserted }
        guard !added.isEmpty else { return }

        history.append(contentsOf: added)
        if history.count > maxHistory {
            updated.subtract(history.prefix(history.count - maxHistory))
            history.removeFirst(history.count - maxHistory)
        }
        readArticles = updated
        saveReadArticles()
    }

    func isRead(_ articleLink: String) -> Bool {
        readArticles.contains(articleLink)
    }

    private func saveReadArticles() {
        if let encoded = try? JSONEncoder().encode(history) {
            defaults.set(encoded, forKey: readArticlesKey)
        }
    }
}
