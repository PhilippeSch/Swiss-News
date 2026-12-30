import Foundation

/// Saves the texts of all listed articles for offline reading, a few at a time
/// and only while no feeds are loading. Images are never fetched ahead: they
/// take the most data and storage.
@MainActor
final class ArticlePrefetcher: ObservableObject {
    struct Progress: Equatable {
        let done: Int
        let total: Int
    }

    /// Nil while nothing is being saved.
    @Published private(set) var progress: Progress?

    /// Parsing pages is heavy for a watch, so this stays low.
    private static let maxConcurrentDownloads = 2
    /// This many connection failures in a row mean the watch is offline.
    private static let maxConnectionFailures = 3

    private enum Outcome {
        case saved
        case unreadable
        case noConnection
    }

    private let loader: ArticleLoader
    private var task: Task<Void, Never>?
    /// Pages without readable text. Not tried again until the next launch.
    private var unreadableLinks: Set<String> = []

    init(loader: ArticleLoader) {
        self.loader = loader
    }

    /// Saves what is missing, in the given order, and drops texts of articles
    /// that are no longer listed.
    func start(links: [String], keeping listedLinks: [String]) {
        cancel()
        task = Task(priority: .utility) { [weak self] in
            await self?.run(links: links, keeping: listedLinks)
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        progress = nil
    }

    func waitUntilFinished() async {
        await task?.value
    }

    private func run(links: [String], keeping listedLinks: [String]) async {
        await loader.store.removeAll(except: listedLinks)
        let missing = await loader.store.missing(from: links).filter { !unreadableLinks.contains($0) }
        guard !missing.isEmpty, !Task.isCancelled else { return }

        progress = Progress(done: 0, total: missing.count)
        let loader = loader
        var done = 0
        var connectionFailures = 0

        await withTaskGroup(of: (String, Outcome).self) { group in
            var pending = missing.makeIterator()
            for _ in 0..<Self.maxConcurrentDownloads {
                guard let link = pending.next() else { break }
                group.addTask { (link, await Self.save(link, using: loader)) }
            }

            while let (link, outcome) = await group.next() {
                guard !Task.isCancelled else { break }
                done += 1
                progress = Progress(done: done, total: missing.count)

                switch outcome {
                case .saved:
                    connectionFailures = 0
                case .unreadable:
                    connectionFailures = 0
                    unreadableLinks.insert(link)
                case .noConnection:
                    connectionFailures += 1
                }
                guard connectionFailures < Self.maxConnectionFailures else {
                    group.cancelAll()
                    break
                }

                if let link = pending.next() {
                    group.addTask { (link, await Self.save(link, using: loader)) }
                }
            }
        }

        // A cancelled run must not clear the progress of the one replacing it.
        if !Task.isCancelled {
            progress = nil
        }
    }

    private nonisolated static func save(_ link: String, using loader: ArticleLoader) async -> Outcome {
        do {
            _ = try await loader.download(link, isPrefetch: true)
            return .saved
        } catch let error as URLError where error.code != .badServerResponse
            && error.code != .badURL
            && error.code != .cannotDecodeContentData
            && error.code != .dataLengthExceedsMaximum {
            return .noConnection
        } catch {
            return .unreadable
        }
    }
}
