import SwiftUI

extension URLError {
    /// The watch itself knows that it has no network. No need to wait for more.
    var isWithoutNetwork: Bool {
        switch code {
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff, .callIsActive: true
        default: false
        }
    }

    /// No server answered. The connection is gone, or this one server is.
    var isConnectionFailure: Bool {
        switch code {
        case .timedOut, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .networkConnectionLost,
             .secureConnectionFailed: true
        default: isWithoutNetwork
        }
    }
}

extension EnvironmentValues {
    /// True when the last check reached no server.
    @Entry var isOffline = false
    /// Call when a request got no answer, or to find out if the connection is back.
    @Entry var checkConnection = ConnectionCheck(parser: nil)
}

/// Starts a connection check. Comparable, unlike a closure, so passing it down
/// does not redraw every row whenever something else changes.
struct ConnectionCheck: Equatable {
    let parser: RSSFeedParser?

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.parser === rhs.parser }

    @MainActor
    func callAsFunction() {
        Task { await parser?.checkConnection() }
    }
}
