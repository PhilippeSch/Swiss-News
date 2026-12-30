import Foundation

class Settings: ObservableObject {
    @Published var cutoffHours: Double {
        didSet {
            saveCutoffHours()
        }
    }
    @Published var selectedCategories: Set<String> {
        didSet {
            saveSelectedCategories()
        }
    }
    @Published var categoryOrder: [NewsCategory.CategoryGroup]
    @Published var selectedSources: Set<String> {
        didSet {
            saveSelectedSources()
        }
    }
    
    /// Whether article texts are saved for reading without a connection.
    @Published var savesArticlesOffline: Bool {
        didSet {
            defaults.set(savesArticlesOffline, forKey: Constants.UserDefaults.savesArticlesOfflineKey)
        }
    }
    
    private let defaults = UserDefaults.standard
    
    var isFirstLaunch: Bool {
        get { defaults.object(forKey: Constants.UserDefaults.firstLaunchKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Constants.UserDefaults.firstLaunchKey) }
    }
    
    init() {
        // First initialize all stored properties
        // 0 stands for "no limit", so it must not be mistaken for "not set".
        self.cutoffHours = UserDefaults.standard
            .object(forKey: Constants.UserDefaults.cutoffHoursKey) as? Double ?? 48.0
        
        self.savesArticlesOffline = UserDefaults.standard
            .object(forKey: Constants.UserDefaults.savesArticlesOfflineKey) as? Bool ?? true
        
        // Initialize categories
        if let data = UserDefaults.standard.data(forKey: Constants.UserDefaults.selectedCategoriesKey),
           let decoded = try? JSONDecoder().decode(Set<String>.self, from: data) {
            self.selectedCategories = decoded
        } else {
            self.selectedCategories = NewsCategory.defaultCategories(forSources: NewsSource.defaultSources)
        }
        
        // Initialize sources
        if let data = UserDefaults.standard.data(forKey: Constants.UserDefaults.selectedSourcesKey),
           let decoded = try? JSONDecoder().decode(Set<String>.self, from: data) {
            self.selectedSources = decoded
        } else {
            self.selectedSources = NewsSource.defaultSources
        }
        
        // Initialize category order
        if let data = UserDefaults.standard.data(forKey: Constants.UserDefaults.categoryOrderKey),
           let decoded = try? JSONDecoder().decode([NewsCategory.CategoryGroup].self, from: data) {
            self.categoryOrder = decoded
        } else {
            self.categoryOrder = NewsCategory.CategoryGroup.allCases.sorted(by: { $0.sortOrder < $1.sortOrder })
        }
        
        // After all properties are initialized, setup observers
        setupObservers()
    }
    
    private func setupObservers() {
        let defaults = UserDefaults.standard

        if !defaults.bool(forKey: Constants.UserDefaults.selectedCategoriesInitializedKey) {
            if let encoded = try? JSONEncoder().encode(Array(selectedCategories)) {
                defaults.set(encoded, forKey: Constants.UserDefaults.selectedCategoriesKey)
                defaults.set(true, forKey: Constants.UserDefaults.selectedCategoriesInitializedKey)
            }
        }

        if defaults.object(forKey: Constants.UserDefaults.cutoffHoursKey) == nil {
            defaults.set(self.cutoffHours, forKey: Constants.UserDefaults.cutoffHoursKey)
        }
    }

    #if DEBUG
    static func resetAllSettings() {
        // Löscht alle UserDefaults
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }

        // Setzt Default-Werte zurück
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: Constants.UserDefaults.selectedCategoriesKey)
        defaults.removeObject(forKey: Constants.UserDefaults.selectedSourcesKey)
        defaults.removeObject(forKey: Constants.UserDefaults.categoryOrderKey)
        defaults.removeObject(forKey: Constants.UserDefaults.cutoffHoursKey)
        defaults.removeObject(forKey: Constants.UserDefaults.selectedCategoriesInitializedKey)
        defaults.removeObject(forKey: Constants.UserDefaults.firstLaunchKey)
    }
    #endif
    
    func resetToDefaults() {
        selectedCategories = NewsCategory.defaultCategories(forSources: NewsSource.defaultSources)
        selectedSources = NewsSource.defaultSources
        cutoffHours = 48.0
        
        // Speichert die Standardwerte
        saveSelectedCategories()
        saveSelectedSources()
    }
    
    func saveSelectedCategories() {
        if let encoded = try? JSONEncoder().encode(selectedCategories) {
            defaults.set(encoded, forKey: Constants.UserDefaults.selectedCategoriesKey)
        }
    }
    
    func saveSelectedSources() {
        if let encoded = try? JSONEncoder().encode(selectedSources) {
            defaults.set(encoded, forKey: Constants.UserDefaults.selectedSourcesKey)
        }
    }
    
    func saveCutoffHours() {
        defaults.set(cutoffHours, forKey: Constants.UserDefaults.cutoffHoursKey)
    }
    
    func resetFirstLaunch() {
        isFirstLaunch = true
    }
    
    /// The categories to load, in display order.
    var activeCategories: [NewsCategory] {
        NewsCategory.available.filter {
            selectedSources.contains($0.sourceId) && selectedCategories.contains($0.id)
        }
    }

    /// Switches to exactly these sources. A source without any selected
    /// category starts with its defaults; earlier choices are kept.
    func apply(sources: Set<String>) {
        for sourceId in sources {
            enableDefaultCategories(ifNoneSelectedFor: sourceId)
        }
        selectedSources = sources
    }

    func setSource(_ sourceId: String, enabled: Bool) {
        if enabled {
            enableDefaultCategories(ifNoneSelectedFor: sourceId)
            selectedSources.insert(sourceId)
        } else {
            selectedSources.remove(sourceId)
        }
    }

    private func enableDefaultCategories(ifNoneSelectedFor sourceId: String) {
        let own = Set(NewsCategory.categories(forSource: sourceId).map(\.id))
        guard own.isDisjoint(with: selectedCategories) else { return }
        selectedCategories.formUnion(NewsCategory.defaultCategories(forSources: [sourceId]))
    }
}
