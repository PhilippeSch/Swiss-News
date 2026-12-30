import SwiftUI

enum Constants {
    enum UI {
        static let cornerRadius: CGFloat = 8
        static let defaultPadding: CGFloat = 16
        static let minimumScale: CGFloat = 0.8
        static let readArticleOpacity: CGFloat = 0.6
    }
    
    enum Network {
        /// Short, so one dead publisher does not hold up a refresh.
        static let timeoutInterval: TimeInterval = 15
        static let cacheValidityDuration: TimeInterval = 300
    }
    
    enum Feed {
        /// Articles kept per category.
        static let maxItemsPerCategory = 80
        /// Shown when a quiet category has nothing inside the time filter.
        static let quietCategoryItemCount = 5
        static let maxHeadlines = 200
        static let maxOfflineArticles = 400
    }
    
    enum UserDefaults {
        static let selectedCategoriesKey = "selectedCategories"
        static let selectedCategoriesInitializedKey = "selectedCategoriesInitialized"
        static let selectedSourcesKey = "selectedSources"
        static let categoryOrderKey = "categoryOrder"
        static let cutoffHoursKey = "cutoffHours"
        static let firstLaunchKey = "firstLaunch"
        static let readArticlesKey = "readArticles"
        static let savesArticlesOfflineKey = "savesArticlesOffline"
    }
} 