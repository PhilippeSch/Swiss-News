import Foundation

/// The session everything networking should go through, so UI tests can serve
/// canned responses instead of reaching the network.
enum AppURLSession {
    static var `default`: URLSession {
        #if DEBUG
        if UITestSupport.hasNoConnection {
            UITestSupport.unansweredSession
        } else if UITestSupport.isActive {
            UITestSupport.makeSession()
        } else {
            .shared
        }
        #else
        .shared
        #endif
    }

    /// Images already seen, so they can be shown without a connection. Apart
    /// from the shared cache, where feeds and pages would push them out.
    static let imageStore = URLCache(
        memoryCapacity: 0,
        diskCapacity: 50 * 1024 * 1024,
        directory: URL.cachesDirectory.appending(path: "ArticleImages")
    )
}
