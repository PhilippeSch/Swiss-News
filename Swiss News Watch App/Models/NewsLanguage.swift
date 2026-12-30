import Foundation

/// The languages news sources publish in. Used to keep the source list short:
/// people only see sources in the languages they picked.
enum NewsLanguage: String, CaseIterable, Identifiable, Codable {
    case german = "de"
    case french = "fr"
    case italian = "it"
    case english = "en"

    var id: String { rawValue }

    /// The language's own name, so it is readable whatever the watch is set to.
    var nativeName: String {
        switch self {
        case .german: return "Deutsch"
        case .french: return "Français"
        case .italian: return "Italiano"
        case .english: return "English"
        }
    }

    /// Sources switched on when this language is picked.
    var defaultSources: Set<String> {
        switch self {
        case .german: return ["nzz", "srf"]
        case .french: return ["rts", "letemps"]
        case .italian: return ["rsi", "tio"]
        case .english: return ["swissinfo_en"]
        }
    }

    /// The watch's language if there are sources for it, otherwise German.
    static func preferred(from identifiers: [String] = Locale.preferredLanguages) -> NewsLanguage {
        guard let code = identifiers.first?.prefix(2).lowercased() else { return .german }
        return NewsLanguage(rawValue: code) ?? .german
    }
}
