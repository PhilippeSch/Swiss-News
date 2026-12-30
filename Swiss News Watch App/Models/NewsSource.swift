import Foundation

struct NewsSource: Identifiable, Hashable {
    let id: String
    let name: String
    /// The publisher's own logo in the asset catalog.
    let logoName: String
    let order: Int
    let language: NewsLanguage
    /// Regional titles are listed after the national ones.
    let isRegional: Bool
    /// Many articles are for subscribers only, so just the lead can be shown.
    let hasPaywall: Bool

    init(
        id: String,
        name: String,
        logoName: String,
        order: Int,
        language: NewsLanguage = .german,
        isRegional: Bool = false,
        hasPaywall: Bool = false
    ) {
        self.id = id
        self.name = name
        self.logoName = logoName
        self.order = order
        self.language = language
        self.isRegional = isRegional
        self.hasPaywall = hasPaywall
    }

    /// Sorted by `order`, with NZZ first. The home screen follows this order.
    static let available: [NewsSource] = [
        // German
        NewsSource(id: "nzz", name: "NZZ", logoName: "nzz_logo", order: 1),
        NewsSource(id: "srf", name: "SRF", logoName: "srf_logo", order: 2),
        NewsSource(id: "20min", name: "20 Minuten", logoName: "20min_logo", order: 3),
        NewsSource(id: "blick", name: "Blick", logoName: "blick_logo", order: 4),
        NewsSource(id: "watson", name: "Watson", logoName: "watson_logo", order: 5),
        NewsSource(id: "tagi", name: "Tages-Anzeiger", logoName: "tagi_logo", order: 6, hasPaywall: true),
        NewsSource(id: "cash", name: "cash", logoName: "cash_logo", order: 7),
        NewsSource(id: "swissinfo_de", name: "Swissinfo", logoName: "swissinfo_logo", order: 8),
        NewsSource(id: "bund", name: "Der Bund", logoName: "bund_logo", order: 9, isRegional: true, hasPaywall: true),
        NewsSource(id: "bz", name: "Berner Zeitung", logoName: "bz_logo", order: 10, isRegional: true, hasPaywall: true),
        NewsSource(id: "baz", name: "Basler Zeitung", logoName: "baz_logo", order: 11, isRegional: true, hasPaywall: true),
        NewsSource(id: "luzerner", name: "Luzerner Zeitung", logoName: "luzerner_logo", order: 12, isRegional: true, hasPaywall: true),
        NewsSource(id: "aargauer", name: "Aargauer Zeitung", logoName: "aargauer_logo", order: 13, isRegional: true, hasPaywall: true),
        NewsSource(id: "tagblatt", name: "St. Galler Tagblatt", logoName: "tagblatt_logo", order: 14, isRegional: true, hasPaywall: true),
        NewsSource(id: "suedostschweiz", name: "Südostschweiz", logoName: "suedostschweiz_logo", order: 15, isRegional: true, hasPaywall: true),
        // French
        NewsSource(id: "rts", name: "RTS", logoName: "rts_logo", order: 16, language: .french),
        NewsSource(id: "letemps", name: "Le Temps", logoName: "letemps_logo", order: 17, language: .french, hasPaywall: true),
        NewsSource(id: "20minutes", name: "20 minutes", logoName: "20minutes_logo", order: 18, language: .french),
        NewsSource(id: "blick_fr", name: "Blick", logoName: "blick_fr_logo", order: 19, language: .french),
        NewsSource(id: "swissinfo_fr", name: "Swissinfo", logoName: "swissinfo_logo", order: 20, language: .french),
        NewsSource(id: "24heures", name: "24 Heures", logoName: "24heures_logo", order: 21, language: .french, isRegional: true, hasPaywall: true),
        NewsSource(id: "tdg", name: "Tribune de Genève", logoName: "tdg_logo", order: 22, language: .french, isRegional: true, hasPaywall: true),
        // Italian
        NewsSource(id: "rsi", name: "RSI", logoName: "rsi_logo", order: 23, language: .italian),
        NewsSource(id: "tio", name: "Tio", logoName: "tio_logo", order: 24, language: .italian),
        NewsSource(id: "laregione", name: "laRegione", logoName: "laregione_logo", order: 25, language: .italian, hasPaywall: true),
        NewsSource(id: "swissinfo_it", name: "Swissinfo", logoName: "swissinfo_logo", order: 26, language: .italian),
        // English
        NewsSource(id: "swissinfo_en", name: "Swissinfo", logoName: "swissinfo_logo", order: 27, language: .english),
        NewsSource(id: "thelocal", name: "The Local", logoName: "thelocal_logo", order: 28, language: .english, hasPaywall: true)
    ]

    static let byId: [String: NewsSource] = Dictionary(uniqueKeysWithValues: available.map { ($0.id, $0) })

    /// Used until the welcome screen has been completed.
    static let defaultSources: Set<String> = NewsLanguage.german.defaultSources
}
