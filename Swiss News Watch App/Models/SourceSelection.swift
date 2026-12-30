import Foundation

/// The languages and sources being picked on the welcome screen, before they
/// are written to the settings.
struct SourceSelection: Equatable {
    private(set) var languages: Set<NewsLanguage>
    private(set) var sources: Set<String>

    /// Starts with one language and its default sources.
    init(language: NewsLanguage) {
        languages = [language]
        sources = language.defaultSources
    }

    mutating func toggle(_ language: NewsLanguage) {
        if languages.remove(language) != nil {
            sources.subtract(NewsSource.available.filter { $0.language == language }.map(\.id))
        } else {
            languages.insert(language)
            sources.formUnion(language.defaultSources)
        }
    }

    mutating func toggle(sourceId: String) {
        if sources.remove(sourceId) == nil {
            sources.insert(sourceId)
        }
    }
}
