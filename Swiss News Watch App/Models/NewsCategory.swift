import Foundation

struct NewsCategory: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let feedURL: String
    let group: CategoryGroup
    let sourceId: String
    
    enum CategoryGroup: String, Codable, Identifiable, CaseIterable {
        case news
        case sport
        case knowledge
        case culture
        
        var id: String { self.rawValue }
        
        var sortOrder: Int {
            switch self {
            case .news: return 0
            case .sport: return 1
            case .knowledge: return 2
            case .culture: return 3
            }
        }
        
        var title: String {
            switch self {
            case .news: return String(localized: "News")
            case .sport: return String(localized: "Sport")
            case .culture: return String(localized: "Kultur")
            case .knowledge: return String(localized: "Wissen")
            }
        }
    }

    /// Every category, in the order of `NewsSource.available`, so NZZ leads.
    static let available: [NewsCategory] = NewsSource.available.flatMap { source in
        catalog.filter { $0.sourceId == source.id }
    }

    static let byId: [String: NewsCategory] = Dictionary(uniqueKeysWithValues: available.map { ($0.id, $0) })

    /// Grouped by source; `available` puts the sources in order.
    private static let catalog: [NewsCategory] = [
        // SRF News Group
        NewsCategory(id: "srf_news_all", title: "News", feedURL: "https://www.srf.ch/news/bnf/rss/1646", group: .news, sourceId: "srf"),
        NewsCategory(id: "srf_news_latest", title: "Das Neueste", feedURL: "https://www.srf.ch/news/bnf/rss/19032223", group: .news, sourceId: "srf"),
        NewsCategory(id: "srf_news_swiss", title: "Schweiz", feedURL: "https://www.srf.ch/news/bnf/rss/1890", group: .news, sourceId: "srf"),
        NewsCategory(id: "srf_news_international", title: "International", feedURL: "https://www.srf.ch/news/bnf/rss/1922", group: .news, sourceId: "srf"),
        NewsCategory(id: "srf_news_economy", title: "Wirtschaft", feedURL: "https://www.srf.ch/news/bnf/rss/1926", group: .news, sourceId: "srf"),
        
        // SRF Sport Group
        NewsCategory(id: "srf_sport_all", title: "Sport", feedURL: "https://www.srf.ch/sport/bnf/rss/718", group: .sport, sourceId: "srf"),
        NewsCategory(id: "srf_sport_football", title: "Fussball", feedURL: "https://www.srf.ch/sport/bnf/rss/2562", group: .sport, sourceId: "srf"),
        NewsCategory(id: "srf_sport_hockey", title: "Eishockey", feedURL: "https://www.srf.ch/sport/bnf/rss/3418", group: .sport, sourceId: "srf"),
        NewsCategory(id: "srf_sport_tennis", title: "Tennis", feedURL: "https://www.srf.ch/sport/bnf/rss/2814", group: .sport, sourceId: "srf"),
        NewsCategory(id: "srf_sport_ski", title: "Ski Alpin", feedURL: "https://www.srf.ch/sport/bnf/rss/787950", group: .sport, sourceId: "srf"),
        NewsCategory(id: "srf_sport_athletics", title: "Leichtathletik", feedURL: "https://www.srf.ch/sport/bnf/rss/3042", group: .sport, sourceId: "srf"),
        NewsCategory(id: "srf_sport_motorsport", title: "Motorsport", feedURL: "https://www.srf.ch/sport/bnf/rss/2958", group: .sport, sourceId: "srf"),
        NewsCategory(id: "srf_sport_more", title: "Mehr Sport", feedURL: "https://www.srf.ch/sport/bnf/rss/3010", group: .sport, sourceId: "srf"),
        
        // SRF Culture Group
        NewsCategory(id: "srf_culture_all", title: "Kultur", feedURL: "https://www.srf.ch/kultur/bnf/rss/454", group: .culture, sourceId: "srf"),
        NewsCategory(id: "srf_culture_film", title: "Film & Serien", feedURL: "https://www.srf.ch/kultur/bnf/rss/8726", group: .culture, sourceId: "srf"),
        NewsCategory(id: "srf_culture_society", title: "Gesellschaft & Religion", feedURL: "https://www.srf.ch/kultur/bnf/rss/8798", group: .culture, sourceId: "srf"),
        NewsCategory(id: "srf_culture_literature", title: "Literatur", feedURL: "https://www.srf.ch/kultur/bnf/rss/8762", group: .culture, sourceId: "srf"),
        NewsCategory(id: "srf_culture_music", title: "Musik", feedURL: "https://www.srf.ch/kultur/bnf/rss/8738", group: .culture, sourceId: "srf"),
        NewsCategory(id: "srf_culture_art", title: "Kunst", feedURL: "https://www.srf.ch/kultur/bnf/rss/8774", group: .culture, sourceId: "srf"),
        NewsCategory(id: "srf_culture_stage", title: "Bühne", feedURL: "https://www.srf.ch/kultur/bnf/rss/8786", group: .culture, sourceId: "srf"),
        
        // SRF Knowledge Group
        NewsCategory(id: "srf_knowledge_all", title: "Wissen", feedURL: "https://www.srf.ch/bnf/rss/630", group: .knowledge, sourceId: "srf"),
        NewsCategory(id: "srf_knowledge_health", title: "Gesundheit", feedURL: "https://www.srf.ch/bnf/rss/19919909", group: .knowledge, sourceId: "srf"),
        NewsCategory(id: "srf_knowledge_sustainability", title: "Nachhaltigkeit", feedURL: "https://www.srf.ch/bnf/rss/19920002", group: .knowledge, sourceId: "srf"),
        NewsCategory(id: "srf_knowledge_human", title: "Mensch", feedURL: "https://www.srf.ch/bnf/rss/19920107", group: .knowledge, sourceId: "srf"),
        NewsCategory(id: "srf_knowledge_nature", title: "Natur & Tiere", feedURL: "https://www.srf.ch/bnf/rss/19920818", group: .knowledge, sourceId: "srf"),
        NewsCategory(id: "srf_knowledge_tech", title: "Technik", feedURL: "https://www.srf.ch/bnf/rss/19920122", group: .knowledge, sourceId: "srf"),
        
        // NZZ News Group
        NewsCategory(id: "nzz_news_recent", title: "Neuestes", feedURL: "https://www.nzz.ch/recent.rss", group: .news, sourceId: "nzz"),
        NewsCategory(id: "nzz_news_top", title: "Topthemen", feedURL: "https://www.nzz.ch/startseite.rss", group: .news, sourceId: "nzz"),
        NewsCategory(id: "nzz_news_international", title: "International", feedURL: "https://www.nzz.ch/international.rss", group: .news, sourceId: "nzz"),
        NewsCategory(id: "nzz_news_swiss", title: "Schweiz", feedURL: "https://www.nzz.ch/schweiz.rss", group: .news, sourceId: "nzz"),
        NewsCategory(id: "nzz_news_economy", title: "Wirtschaft", feedURL: "https://www.nzz.ch/wirtschaft.rss", group: .news, sourceId: "nzz"),
        NewsCategory(id: "nzz_news_finance", title: "Finanzen", feedURL: "https://www.nzz.ch/finanzen.rss", group: .news, sourceId: "nzz"),
        NewsCategory(id: "nzz_news_zurich", title: "Zürich", feedURL: "https://www.nzz.ch/zuerich.rss", group: .news, sourceId: "nzz"),
        NewsCategory(id: "nzz_news_panorama", title: "Panorama", feedURL: "https://www.nzz.ch/panorama.rss", group: .news, sourceId: "nzz"),
        
        // NZZ Sport Group
        NewsCategory(id: "nzz_sport_all", title: "Sport", feedURL: "https://www.nzz.ch/sport.rss", group: .sport, sourceId: "nzz"),
        
        // NZZ Knowledge Group
        NewsCategory(id: "nzz_knowledge_science", title: "Wissenschaft", feedURL: "https://www.nzz.ch/wissenschaft.rss", group: .knowledge, sourceId: "nzz"),
        NewsCategory(id: "nzz_knowledge_tech", title: "Technologie", feedURL: "https://www.nzz.ch/technologie.rss", group: .knowledge, sourceId: "nzz"),
        NewsCategory(id: "nzz_knowledge_auto", title: "Auto", feedURL: "https://www.nzz.ch/mobilitaet/auto-mobil.rss", group: .knowledge, sourceId: "nzz"),
        
        // NZZ Culture Group
        NewsCategory(id: "nzz_culture_all", title: "Feuilleton", feedURL: "https://www.nzz.ch/feuilleton.rss", group: .culture, sourceId: "nzz"),
        
        // 20 Minuten News Group
        NewsCategory(id: "20min_news_all", title: "News", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/front", group: .news, sourceId: "20min"),
        NewsCategory(id: "20min_news_swiss", title: "Schweiz", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/schweiz", group: .news, sourceId: "20min"),
        NewsCategory(id: "20min_news_international", title: "International", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/ausland", group: .news, sourceId: "20min"),
        NewsCategory(id: "20min_news_economy", title: "Wirtschaft", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/wirtschaft", group: .news, sourceId: "20min"),
        NewsCategory(id: "20min_news_digital", title: "Digital", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/digital", group: .news, sourceId: "20min"),
        
        // 20 Minuten Sport Group
        NewsCategory(id: "20min_sport_all", title: "Sport", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/sport", group: .sport, sourceId: "20min"),
        NewsCategory(id: "20min_sport_football", title: "Fussball", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/sport/fussball", group: .sport, sourceId: "20min"),
        NewsCategory(id: "20min_sport_hockey", title: "Eishockey", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/sport/eishockey", group: .sport, sourceId: "20min"),
        NewsCategory(id: "20min_sport_winter", title: "Wintersport", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/sport/wintersport", group: .sport, sourceId: "20min"),
        NewsCategory(id: "20min_sport_tennis", title: "Tennis", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/sport/tennis", group: .sport, sourceId: "20min"),
        NewsCategory(id: "20min_sport_motorsport", title: "Motorsport", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/sport/motorsport", group: .sport, sourceId: "20min"),
        NewsCategory(id: "20min_sport_more", title: "Weitere Sportarten", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/sport/weitere-sportarten", group: .sport, sourceId: "20min"),
        
        // 20 Minuten Knowledge Group
        NewsCategory(id: "20min_knowledge_all", title: "Wissen", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/wissen", group: .knowledge, sourceId: "20min"),
        NewsCategory(id: "20min_knowledge_health", title: "Gesundheit", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/gesundheit", group: .knowledge, sourceId: "20min"),
        
        // 20 Minuten Culture Group
        NewsCategory(id: "20min_culture_people", title: "People", feedURL: "https://partner-feeds.20min.ch/rss/20minuten/people", group: .culture, sourceId: "20min"),
        
        // RSI News Group
        NewsCategory(id: "rsi_news_all", title: "Info", feedURL: "https://www.rsi.ch/info/?f=rss", group: .news, sourceId: "rsi"),
        NewsCategory(id: "rsi_news_swiss", title: "Svizzera", feedURL: "https://www.rsi.ch/info/svizzera/?f=rss", group: .news, sourceId: "rsi"),
        NewsCategory(id: "rsi_news_international", title: "Mondo", feedURL: "https://www.rsi.ch/info/mondo/?f=rss", group: .news, sourceId: "rsi"),
        NewsCategory(id: "rsi_news_economy", title: "Economia", feedURL: "https://www.rsi.ch/info/economia/?f=rss", group: .news, sourceId: "rsi"),
        
        // RSI Sport Group
        NewsCategory(id: "rsi_sport_all", title: "Sport", feedURL: "https://www.rsi.ch/sport/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_hockey", title: "Hockey", feedURL: "https://www.rsi.ch/sport/hockey/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_football", title: "Calcio", feedURL: "https://www.rsi.ch/sport/calcio/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_winter", title: "Sport invernali", feedURL: "https://www.rsi.ch/sport/sci/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_tennis", title: "Tennis", feedURL: "https://www.rsi.ch/sport/tennis/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_motorsport", title: "Motori", feedURL: "https://www.rsi.ch/sport/motori/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_cycling", title: "Ciclismo", feedURL: "https://www.rsi.ch/sport/ciclismo/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_basketball", title: "Basket", feedURL: "https://www.rsi.ch/sport/basket/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_swimming", title: "Nuoto", feedURL: "https://www.rsi.ch/sport/nuoto/?f=rss", group: .sport, sourceId: "rsi"),
        NewsCategory(id: "rsi_sport_more", title: "Altri sport", feedURL: "https://www.rsi.ch/sport/altri/?f=rss", group: .sport, sourceId: "rsi"),
        
        // RSI Culture Group
        NewsCategory(id: "rsi_culture_all", title: "Cultura", feedURL: "https://www.rsi.ch/info/cultura-e-spettacoli/?f=rss", group: .culture, sourceId: "rsi"),
        
        // RSI Knowledge Group
        NewsCategory(id: "rsi_knowledge_environment", title: "Ambiente", feedURL: "https://www.rsi.ch/info/ambiente/?f=rss", group: .knowledge, sourceId: "rsi"),
        NewsCategory(id: "rsi_knowledge_consumer", title: "Consumi", feedURL: "https://www.rsi.ch/info/consumi/?f=rss", group: .knowledge, sourceId: "rsi"),
        NewsCategory(id: "rsi_knowledge_health", title: "Salute", feedURL: "https://www.rsi.ch/info/salute/?f=rss", group: .knowledge, sourceId: "rsi"),
        
        // 24Heures News Group
        NewsCategory(id: "24heures_news_flash", title: "Flash info", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/la-une", group: .news, sourceId: "24heures"),
        NewsCategory(id: "24heures_news_switzerland", title: "Suisse", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/suisse", group: .news, sourceId: "24heures"),
        NewsCategory(id: "24heures_news_international", title: "Monde", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/monde", group: .news, sourceId: "24heures"),
        NewsCategory(id: "24heures_news_economy", title: "Économie", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/economie", group: .news, sourceId: "24heures"),
        NewsCategory(id: "24heures_news_opinion", title: "Opinion", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/opinion", group: .news, sourceId: "24heures"),
        NewsCategory(id: "24heures_news_vaud", title: "Vaud", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/vaud-regions", group: .news, sourceId: "24heures"),
        NewsCategory(id: "24heures_news_environment", title: "Environnement", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/environnement", group: .news, sourceId: "24heures"),
        
        // 24Heures Sport Group
        NewsCategory(id: "24heures_sport_all", title: "Sport", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/sports", group: .sport, sourceId: "24heures"),
        NewsCategory(id: "24heures_sport_ski", title: "Ski Alpin", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/sports/ski-alpin", group: .sport, sourceId: "24heures"),
        NewsCategory(id: "24heures_sport_lhc", title: "Lausanne HC", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/sports/lhc", group: .sport, sourceId: "24heures"),
        NewsCategory(id: "24heures_sport_ls", title: "Lausanne Sport", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/sports/ls", group: .sport, sourceId: "24heures"),
        
        // 24Heures Culture Group
        NewsCategory(id: "24heures_culture_all", title: "Culture", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/culture", group: .culture, sourceId: "24heures"),
        
        // 24Heures Knowledge Group
        NewsCategory(id: "24heures_knowledge_all", title: "Savoir", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/savoirs", group: .knowledge, sourceId: "24heures"),
        NewsCategory(id: "24heures_knowledge_tech", title: "Technologie", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/24heures/savoirs/technologie", group: .knowledge, sourceId: "24heures"),
        
        // Le Temps News Group
        NewsCategory(id: "letemps_news_all", title: "Tous les articles", feedURL: "https://www.letemps.ch/articles.rss", group: .news, sourceId: "letemps"),
        NewsCategory(id: "letemps_news_world", title: "Monde", feedURL: "https://www.letemps.ch/monde.rss", group: .news, sourceId: "letemps"),
        NewsCategory(id: "letemps_news_switzerland", title: "Suisse", feedURL: "https://www.letemps.ch/suisse.rss", group: .news, sourceId: "letemps"),
        NewsCategory(id: "letemps_news_economy", title: "Économie", feedURL: "https://www.letemps.ch/economie.rss", group: .news, sourceId: "letemps"),
        NewsCategory(id: "letemps_news_opinions", title: "Opinions", feedURL: "https://www.letemps.ch/opinions.rss", group: .news, sourceId: "letemps"),
        NewsCategory(id: "letemps_news_society", title: "Société", feedURL: "https://www.letemps.ch/societe.rss", group: .news, sourceId: "letemps"),
        NewsCategory(id: "letemps_news_grands_formats", title: "Grands formats", feedURL: "https://www.letemps.ch/grands-formats.rss", group: .news, sourceId: "letemps"),
        
        // Le Temps Sport Group
        NewsCategory(id: "letemps_sport_all", title: "Sport", feedURL: "https://www.letemps.ch/sport.rss", group: .sport, sourceId: "letemps"),
        
        // Le Temps Culture Group
        NewsCategory(id: "letemps_culture_all", title: "Culture", feedURL: "https://www.letemps.ch/culture.rss", group: .culture, sourceId: "letemps"),
        NewsCategory(id: "letemps_culture_gastronomie", title: "Gastronomie & Vin", feedURL: "https://www.letemps.ch/gastronomie-vin.rss", group: .culture, sourceId: "letemps"),
        
        // Le Temps Knowledge Group
        NewsCategory(id: "letemps_knowledge_sciences", title: "Sciences", feedURL: "https://www.letemps.ch/sciences.rss", group: .knowledge, sourceId: "letemps"),
        NewsCategory(id: "letemps_knowledge_cyber", title: "Cyber", feedURL: "https://www.letemps.ch/cyber.rss", group: .knowledge, sourceId: "letemps"),
        NewsCategory(id: "letemps_knowledge_data", title: "Data", feedURL: "https://www.letemps.ch/data.rss", group: .knowledge, sourceId: "letemps"),
        NewsCategory(id: "letemps_knowledge_immobilier", title: "Immobilier", feedURL: "https://www.letemps.ch/immobilier.rss", group: .knowledge, sourceId: "letemps"),

        // Blick
        NewsCategory(id: "blick_news_all", title: "News", feedURL: "https://www.blick.ch/rss.xml", group: .news, sourceId: "blick"),
        NewsCategory(id: "blick_news_swiss", title: "Schweiz", feedURL: "https://www.blick.ch/schweiz/rss.xml", group: .news, sourceId: "blick"),
        NewsCategory(id: "blick_news_international", title: "Ausland", feedURL: "https://www.blick.ch/ausland/rss.xml", group: .news, sourceId: "blick"),
        NewsCategory(id: "blick_news_politics", title: "Politik", feedURL: "https://www.blick.ch/politik/rss.xml", group: .news, sourceId: "blick"),
        NewsCategory(id: "blick_news_economy", title: "Wirtschaft", feedURL: "https://www.blick.ch/wirtschaft/rss.xml", group: .news, sourceId: "blick"),
        NewsCategory(id: "blick_sport_all", title: "Sport", feedURL: "https://www.blick.ch/sport/rss.xml", group: .sport, sourceId: "blick"),
        NewsCategory(id: "blick_sport_football", title: "Fussball", feedURL: "https://www.blick.ch/sport/fussball/rss.xml", group: .sport, sourceId: "blick"),
        NewsCategory(id: "blick_sport_hockey", title: "Eishockey", feedURL: "https://www.blick.ch/sport/eishockey/rss.xml", group: .sport, sourceId: "blick"),
        NewsCategory(id: "blick_culture_people", title: "People", feedURL: "https://www.blick.ch/people-tv/rss.xml", group: .culture, sourceId: "blick"),
        NewsCategory(id: "blick_knowledge_health", title: "Gesundheit", feedURL: "https://www.blick.ch/life/gesundheit/rss.xml", group: .knowledge, sourceId: "blick"),

        // Watson
        NewsCategory(id: "watson_news_all", title: "News", feedURL: "https://www.watson.ch/api/2.0/rss/index.xml", group: .news, sourceId: "watson"),

        // Tages-Anzeiger
        NewsCategory(id: "tagi_news_all", title: "Front", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tagesanzeiger/front", group: .news, sourceId: "tagi"),
        NewsCategory(id: "tagi_news_zurich", title: "Zürich", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tagesanzeiger/zuerich", group: .news, sourceId: "tagi"),
        NewsCategory(id: "tagi_news_swiss", title: "Schweiz", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tagesanzeiger/schweiz", group: .news, sourceId: "tagi"),
        NewsCategory(id: "tagi_news_international", title: "Ausland", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tagesanzeiger/ausland", group: .news, sourceId: "tagi"),
        NewsCategory(id: "tagi_news_economy", title: "Wirtschaft", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tagesanzeiger/wirtschaft", group: .news, sourceId: "tagi"),
        NewsCategory(id: "tagi_culture_all", title: "Kultur", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tagesanzeiger/kultur", group: .culture, sourceId: "tagi"),
        NewsCategory(id: "tagi_knowledge_all", title: "Wissen", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tagesanzeiger/wissen", group: .knowledge, sourceId: "tagi"),

        // cash
        NewsCategory(id: "cash_news_top", title: "Topthemen", feedURL: "https://www.cash.ch/feeds/latest/top-news", group: .news, sourceId: "cash"),
        NewsCategory(id: "cash_news_all", title: "Neuestes", feedURL: "https://www.cash.ch/feeds/latest/news", group: .news, sourceId: "cash"),

        // Swissinfo (German)
        NewsCategory(id: "swissinfo_de_news_top", title: "Topthemen", feedURL: "https://cdn.prod.swi-services.ch/rss/ger/rssxml/top-news/rss", group: .news, sourceId: "swissinfo_de"),

        // Der Bund
        NewsCategory(id: "bund_news_all", title: "Front", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/derbund/front", group: .news, sourceId: "bund"),
        NewsCategory(id: "bund_news_bern", title: "Bern", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/derbund/bern", group: .news, sourceId: "bund"),
        NewsCategory(id: "bund_news_swiss", title: "Schweiz", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/derbund/schweiz", group: .news, sourceId: "bund"),
        NewsCategory(id: "bund_news_international", title: "Ausland", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/derbund/ausland", group: .news, sourceId: "bund"),
        NewsCategory(id: "bund_news_economy", title: "Wirtschaft", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/derbund/wirtschaft", group: .news, sourceId: "bund"),
        NewsCategory(id: "bund_culture_all", title: "Kultur", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/derbund/kultur", group: .culture, sourceId: "bund"),
        NewsCategory(id: "bund_knowledge_all", title: "Wissen", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/derbund/wissen", group: .knowledge, sourceId: "bund"),

        // Berner Zeitung
        NewsCategory(id: "bz_news_all", title: "Front", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bernerzeitung/front", group: .news, sourceId: "bz"),
        NewsCategory(id: "bz_news_bern", title: "Bern", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bernerzeitung/bern", group: .news, sourceId: "bz"),
        NewsCategory(id: "bz_news_emmental", title: "Emmental", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bernerzeitung/emmental", group: .news, sourceId: "bz"),
        NewsCategory(id: "bz_news_swiss", title: "Schweiz", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bernerzeitung/schweiz", group: .news, sourceId: "bz"),

        // Basler Zeitung
        NewsCategory(id: "baz_news_all", title: "Front", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bazonline/front", group: .news, sourceId: "baz"),
        NewsCategory(id: "baz_news_basel", title: "Basel", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bazonline/basel", group: .news, sourceId: "baz"),
        NewsCategory(id: "baz_news_swiss", title: "Schweiz", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bazonline/schweiz", group: .news, sourceId: "baz"),
        NewsCategory(id: "baz_news_economy", title: "Wirtschaft", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bazonline/wirtschaft", group: .news, sourceId: "baz"),
        NewsCategory(id: "baz_sport_fcb", title: "FC Basel", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bazonline/sport/fcb", group: .sport, sourceId: "baz"),
        NewsCategory(id: "baz_culture_all", title: "Kultur", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/bazonline/kultur", group: .culture, sourceId: "baz"),

        // Luzerner Zeitung
        NewsCategory(id: "luzerner_news_region", title: "Zentralschweiz", feedURL: "https://www.luzernerzeitung.ch/zentralschweiz.rss", group: .news, sourceId: "luzerner"),
        NewsCategory(id: "luzerner_news_region2", title: "Luzern", feedURL: "https://www.luzernerzeitung.ch/zentralschweiz/luzern.rss", group: .news, sourceId: "luzerner"),
        NewsCategory(id: "luzerner_news_swiss", title: "Schweiz", feedURL: "https://www.luzernerzeitung.ch/schweiz.rss", group: .news, sourceId: "luzerner"),
        NewsCategory(id: "luzerner_news_international", title: "International", feedURL: "https://www.luzernerzeitung.ch/international.rss", group: .news, sourceId: "luzerner"),
        NewsCategory(id: "luzerner_news_economy", title: "Wirtschaft", feedURL: "https://www.luzernerzeitung.ch/wirtschaft.rss", group: .news, sourceId: "luzerner"),
        NewsCategory(id: "luzerner_sport_all", title: "Sport", feedURL: "https://www.luzernerzeitung.ch/sport.rss", group: .sport, sourceId: "luzerner"),
        NewsCategory(id: "luzerner_culture_all", title: "Kultur", feedURL: "https://www.luzernerzeitung.ch/kultur.rss", group: .culture, sourceId: "luzerner"),
        NewsCategory(id: "luzerner_knowledge_life", title: "Leben", feedURL: "https://www.luzernerzeitung.ch/leben.rss", group: .knowledge, sourceId: "luzerner"),

        // Aargauer Zeitung
        NewsCategory(id: "aargauer_news_region", title: "Aargau", feedURL: "https://www.aargauerzeitung.ch/aargau.rss", group: .news, sourceId: "aargauer"),
        NewsCategory(id: "aargauer_news_swiss", title: "Schweiz", feedURL: "https://www.aargauerzeitung.ch/schweiz.rss", group: .news, sourceId: "aargauer"),
        NewsCategory(id: "aargauer_news_international", title: "International", feedURL: "https://www.aargauerzeitung.ch/international.rss", group: .news, sourceId: "aargauer"),
        NewsCategory(id: "aargauer_news_economy", title: "Wirtschaft", feedURL: "https://www.aargauerzeitung.ch/wirtschaft.rss", group: .news, sourceId: "aargauer"),
        NewsCategory(id: "aargauer_sport_all", title: "Sport", feedURL: "https://www.aargauerzeitung.ch/sport.rss", group: .sport, sourceId: "aargauer"),
        NewsCategory(id: "aargauer_culture_all", title: "Kultur", feedURL: "https://www.aargauerzeitung.ch/kultur.rss", group: .culture, sourceId: "aargauer"),
        NewsCategory(id: "aargauer_knowledge_life", title: "Leben", feedURL: "https://www.aargauerzeitung.ch/leben.rss", group: .knowledge, sourceId: "aargauer"),

        // St. Galler Tagblatt
        NewsCategory(id: "tagblatt_news_region", title: "Ostschweiz", feedURL: "https://www.tagblatt.ch/ostschweiz.rss", group: .news, sourceId: "tagblatt"),
        NewsCategory(id: "tagblatt_news_region2", title: "St. Gallen", feedURL: "https://www.tagblatt.ch/ostschweiz/stgallen.rss", group: .news, sourceId: "tagblatt"),
        NewsCategory(id: "tagblatt_news_swiss", title: "Schweiz", feedURL: "https://www.tagblatt.ch/schweiz.rss", group: .news, sourceId: "tagblatt"),
        NewsCategory(id: "tagblatt_news_international", title: "International", feedURL: "https://www.tagblatt.ch/international.rss", group: .news, sourceId: "tagblatt"),
        NewsCategory(id: "tagblatt_news_economy", title: "Wirtschaft", feedURL: "https://www.tagblatt.ch/wirtschaft.rss", group: .news, sourceId: "tagblatt"),
        NewsCategory(id: "tagblatt_sport_all", title: "Sport", feedURL: "https://www.tagblatt.ch/sport.rss", group: .sport, sourceId: "tagblatt"),
        NewsCategory(id: "tagblatt_culture_all", title: "Kultur", feedURL: "https://www.tagblatt.ch/kultur.rss", group: .culture, sourceId: "tagblatt"),
        NewsCategory(id: "tagblatt_knowledge_life", title: "Leben", feedURL: "https://www.tagblatt.ch/leben.rss", group: .knowledge, sourceId: "tagblatt"),

        // Südostschweiz
        NewsCategory(id: "suedostschweiz_news_all", title: "Neuestes", feedURL: "https://www.suedostschweiz.ch/feed", group: .news, sourceId: "suedostschweiz"),
        NewsCategory(id: "suedostschweiz_news_graubuenden", title: "Graubünden", feedURL: "https://www.suedostschweiz.ch/feed/graubuenden", group: .news, sourceId: "suedostschweiz"),
        NewsCategory(id: "suedostschweiz_news_glarus", title: "Glarus", feedURL: "https://www.suedostschweiz.ch/feed/glarus", group: .news, sourceId: "suedostschweiz"),
        NewsCategory(id: "suedostschweiz_news_linth", title: "Linth", feedURL: "https://www.suedostschweiz.ch/feed/linth", group: .news, sourceId: "suedostschweiz"),

        // RTS
        NewsCategory(id: "rts_news_all", title: "Info", feedURL: "https://www.rts.ch/info/?format=rss/news", group: .news, sourceId: "rts"),
        NewsCategory(id: "rts_news_swiss", title: "Suisse", feedURL: "https://www.rts.ch/info/suisse/?format=rss/news", group: .news, sourceId: "rts"),
        NewsCategory(id: "rts_news_international", title: "Monde", feedURL: "https://www.rts.ch/info/monde/?format=rss/news", group: .news, sourceId: "rts"),
        NewsCategory(id: "rts_news_economy", title: "Économie", feedURL: "https://www.rts.ch/info/economie/?format=rss/news", group: .news, sourceId: "rts"),
        NewsCategory(id: "rts_news_regions", title: "Régions", feedURL: "https://www.rts.ch/info/regions/?format=rss/news", group: .news, sourceId: "rts"),
        NewsCategory(id: "rts_sport_all", title: "Sport", feedURL: "https://www.rts.ch/sport/?format=rss/news", group: .sport, sourceId: "rts"),
        NewsCategory(id: "rts_culture_all", title: "Culture", feedURL: "https://www.rts.ch/info/culture/?format=rss/news", group: .culture, sourceId: "rts"),
        NewsCategory(id: "rts_knowledge_all", title: "Sciences & Tech", feedURL: "https://www.rts.ch/info/sciences-tech/?format=rss/news", group: .knowledge, sourceId: "rts"),

        // 20 minutes
        NewsCategory(id: "20minutes_news_all", title: "Actu", feedURL: "https://partner-feeds.20min.ch/rss/20minutes/front", group: .news, sourceId: "20minutes"),
        NewsCategory(id: "20minutes_news_swiss", title: "Suisse", feedURL: "https://partner-feeds.20min.ch/rss/20minutes/suisse", group: .news, sourceId: "20minutes"),
        NewsCategory(id: "20minutes_news_international", title: "Monde", feedURL: "https://partner-feeds.20min.ch/rss/20minutes/monde", group: .news, sourceId: "20minutes"),
        NewsCategory(id: "20minutes_news_economy", title: "Économie", feedURL: "https://partner-feeds.20min.ch/rss/20minutes/economie", group: .news, sourceId: "20minutes"),
        NewsCategory(id: "20minutes_sport_all", title: "Sports", feedURL: "https://partner-feeds.20min.ch/rss/20minutes/sports", group: .sport, sourceId: "20minutes"),
        NewsCategory(id: "20minutes_knowledge_lifestyle", title: "Lifestyle", feedURL: "https://partner-feeds.20min.ch/rss/20minutes/lifestyle", group: .knowledge, sourceId: "20minutes"),
        NewsCategory(id: "20minutes_knowledge_tech", title: "Hi-tech", feedURL: "https://partner-feeds.20min.ch/rss/20minutes/hi-tech", group: .knowledge, sourceId: "20minutes"),

        // Blick (French)
        NewsCategory(id: "blick_fr_news_all", title: "Actu", feedURL: "https://www.blick.ch/fr/rss.xml", group: .news, sourceId: "blick_fr"),
        NewsCategory(id: "blick_fr_news_swiss", title: "Suisse", feedURL: "https://www.blick.ch/fr/suisse/rss.xml", group: .news, sourceId: "blick_fr"),
        NewsCategory(id: "blick_fr_news_international", title: "Monde", feedURL: "https://www.blick.ch/fr/monde/rss.xml", group: .news, sourceId: "blick_fr"),
        NewsCategory(id: "blick_fr_news_economy", title: "Économie", feedURL: "https://www.blick.ch/fr/economie/rss.xml", group: .news, sourceId: "blick_fr"),
        NewsCategory(id: "blick_fr_sport_all", title: "Sport", feedURL: "https://www.blick.ch/fr/sport/rss.xml", group: .sport, sourceId: "blick_fr"),
        NewsCategory(id: "blick_fr_sport_football", title: "Football", feedURL: "https://www.blick.ch/fr/sport/football/rss.xml", group: .sport, sourceId: "blick_fr"),

        // Swissinfo (French)
        NewsCategory(id: "swissinfo_fr_news_top", title: "À la une", feedURL: "https://cdn.prod.swi-services.ch/rss/fre/rssxml/top-news/rss", group: .news, sourceId: "swissinfo_fr"),
        NewsCategory(id: "swissinfo_fr_culture_all", title: "Culture", feedURL: "https://cdn.prod.swi-services.ch/rss/fre/rssxml/culture/rss", group: .culture, sourceId: "swissinfo_fr"),

        // Tribune de Genève
        NewsCategory(id: "tdg_news_all", title: "La une", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/la-une", group: .news, sourceId: "tdg"),
        NewsCategory(id: "tdg_news_geneva", title: "Genève", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/geneve", group: .news, sourceId: "tdg"),
        NewsCategory(id: "tdg_news_swiss", title: "Suisse", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/suisse", group: .news, sourceId: "tdg"),
        NewsCategory(id: "tdg_news_international", title: "Monde", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/monde", group: .news, sourceId: "tdg"),
        NewsCategory(id: "tdg_news_economy", title: "Économie", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/economie", group: .news, sourceId: "tdg"),
        NewsCategory(id: "tdg_news_opinion", title: "Opinion", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/opinion", group: .news, sourceId: "tdg"),
        NewsCategory(id: "tdg_sport_all", title: "Sports", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/sports", group: .sport, sourceId: "tdg"),
        NewsCategory(id: "tdg_culture_all", title: "Culture", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/culture", group: .culture, sourceId: "tdg"),
        NewsCategory(id: "tdg_knowledge_all", title: "Savoirs", feedURL: "https://partner-feeds.publishing.tamedia.ch/rss/tdg/savoirs", group: .knowledge, sourceId: "tdg"),

        // Tio
        NewsCategory(id: "tio_news_all", title: "Notizie", feedURL: "https://media.tio.ch/files/domains/tio.ch/rss/rss_home.xml", group: .news, sourceId: "tio"),
        NewsCategory(id: "tio_news_ticino", title: "Ticino", feedURL: "https://media.tio.ch/files/domains/tio.ch/rss/rss_ticino.xml", group: .news, sourceId: "tio"),
        NewsCategory(id: "tio_news_swiss", title: "Svizzera", feedURL: "https://media.tio.ch/files/domains/tio.ch/rss/rss_svizzera.xml", group: .news, sourceId: "tio"),
        NewsCategory(id: "tio_news_international", title: "Estero", feedURL: "https://media.tio.ch/files/domains/tio.ch/rss/rss_estero.xml", group: .news, sourceId: "tio"),
        NewsCategory(id: "tio_sport_all", title: "Sport", feedURL: "https://media.tio.ch/files/domains/tio.ch/rss/rss_sport.xml", group: .sport, sourceId: "tio"),
        NewsCategory(id: "tio_culture_people", title: "People", feedURL: "https://media.tio.ch/files/domains/tio.ch/rss/rss_people.xml", group: .culture, sourceId: "tio"),

        // laRegione
        NewsCategory(id: "laregione_news_all", title: "Notizie", feedURL: "https://media.laregione.ch/files/domains/laregione.ch/rss/rss_home.xml", group: .news, sourceId: "laregione"),
        NewsCategory(id: "laregione_news_ticino", title: "Ticino", feedURL: "https://media.laregione.ch/files/domains/laregione.ch/rss/rss_ticino.xml", group: .news, sourceId: "laregione"),
        NewsCategory(id: "laregione_news_swiss", title: "Svizzera", feedURL: "https://media.laregione.ch/files/domains/laregione.ch/rss/rss_svizzera.xml", group: .news, sourceId: "laregione"),
        NewsCategory(id: "laregione_news_international", title: "Estero", feedURL: "https://media.laregione.ch/files/domains/laregione.ch/rss/rss_estero.xml", group: .news, sourceId: "laregione"),
        NewsCategory(id: "laregione_sport_all", title: "Sport", feedURL: "https://media.laregione.ch/files/domains/laregione.ch/rss/rss_sport.xml", group: .sport, sourceId: "laregione"),
        NewsCategory(id: "laregione_culture_all", title: "Culture", feedURL: "https://media.laregione.ch/files/domains/laregione.ch/rss/rss_culture.xml", group: .culture, sourceId: "laregione"),

        // Swissinfo (Italian)
        NewsCategory(id: "swissinfo_it_news_top", title: "In primo piano", feedURL: "https://cdn.prod.swi-services.ch/rss/ita/rssxml/top-news/rss", group: .news, sourceId: "swissinfo_it"),

        // Swissinfo (English)
        NewsCategory(id: "swissinfo_en_news_top", title: "Top stories", feedURL: "https://cdn.prod.swi-services.ch/rss/eng/rssxml/top-news/rss", group: .news, sourceId: "swissinfo_en"),
        NewsCategory(id: "swissinfo_en_news_latest", title: "Latest", feedURL: "https://cdn.prod.swi-services.ch/rss/eng/rssxml/latest-news/rss", group: .news, sourceId: "swissinfo_en"),
        NewsCategory(id: "swissinfo_en_news_politics", title: "Politics", feedURL: "https://cdn.prod.swi-services.ch/rss/eng/rssxml/politics/rss", group: .news, sourceId: "swissinfo_en"),
        NewsCategory(id: "swissinfo_en_news_economy", title: "Business", feedURL: "https://cdn.prod.swi-services.ch/rss/eng/rssxml/business/rss", group: .news, sourceId: "swissinfo_en"),
        NewsCategory(id: "swissinfo_en_culture_all", title: "Culture", feedURL: "https://cdn.prod.swi-services.ch/rss/eng/rssxml/culture/rss", group: .culture, sourceId: "swissinfo_en"),

        // The Local
        NewsCategory(id: "thelocal_news_all", title: "News", feedURL: "https://feeds.thelocal.com/rss/ch", group: .news, sourceId: "thelocal")
    ]

    /// Switched on when a source is added. Kept short on purpose: everything
    /// else is one tap away in the settings.
    static let defaultCategories: Set<String> = [
        "nzz_news_top", "nzz_news_swiss", "nzz_news_international", "nzz_news_economy",
        "srf_news_all", "srf_sport_all",
        "20min_news_all",
        "blick_news_all",
        "watson_news_all",
        "tagi_news_all", "tagi_news_zurich",
        "cash_news_top",
        "swissinfo_de_news_top",
        "bund_news_all", "bund_news_bern",
        "bz_news_all", "bz_news_bern",
        "baz_news_all", "baz_news_basel",
        "luzerner_news_region", "luzerner_news_swiss",
        "aargauer_news_region", "aargauer_news_swiss",
        "tagblatt_news_region", "tagblatt_news_swiss",
        "suedostschweiz_news_all",
        "rts_news_all", "rts_sport_all",
        "letemps_news_all",
        "20minutes_news_all",
        "blick_fr_news_all",
        "swissinfo_fr_news_top",
        "24heures_news_flash", "24heures_news_vaud",
        "tdg_news_all", "tdg_news_geneva",
        "rsi_news_all", "rsi_sport_all",
        "tio_news_all", "tio_news_ticino",
        "laregione_news_all", "laregione_news_ticino",
        "swissinfo_it_news_top",
        "swissinfo_en_news_top", "swissinfo_en_news_latest",
        "thelocal_news_all"
    ]

    static func categories(forSource sourceId: String) -> [NewsCategory] {
        available.filter { $0.sourceId == sourceId }
    }

    static func defaultCategories(forSources sourceIds: Set<String>) -> Set<String> {
        Set(available.filter { sourceIds.contains($0.sourceId) && defaultCategories.contains($0.id) }.map(\.id))
    }
}
