//
//  ContentView.swift
//  Swiss News Watch App
//
//  Created by Philippe Scheuber on 31.12.2024.
//

import SwiftUI
import WatchKit

struct ContentView: View {
    @StateObject private var settings: Settings
    @StateObject private var rssParser: RSSFeedParser
    @StateObject private var prefetcher: ArticlePrefetcher
    @StateObject private var readArticlesManager = ReadArticlesManager()
    @State private var currentTime = Date()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showWelcome = false
    @State private var hasCheckedFirstLaunch = false
    /// Drives navigation so returning to the root can be detected.
    @State private var navigationPath: [HomeRoute] = []
    /// The category last opened, so the list can scroll back to it.
    @State private var lastVisitedCategoryId: String?
    
    private let articleLoader: ArticleLoader
    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    
    init() {
        let settings = Settings()
        let articleLoader = ArticleLoader()
        let prefetcher = ArticlePrefetcher(loader: articleLoader)
        self.articleLoader = articleLoader
        self._settings = StateObject(wrappedValue: settings)
        self._prefetcher = StateObject(wrappedValue: prefetcher)
        self._rssParser = StateObject(
            wrappedValue: RSSFeedParser(settings: settings, prefetcher: prefetcher)
        )
    }
    
    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollViewReader { proxy in
                List {
                    HeaderView(
                        lastUpdate: rssParser.state.lastUpdate,
                        currentTime: currentTime,
                        rssParser: rssParser,
                        prefetcher: prefetcher
                    )
                    .id("top")
                    .listRowInsets(EdgeInsets(top: -20, leading: 15, bottom: -8, trailing: 15))
                    .listRowBackground(Color.clear)

                    NewsFeedView(
                        settings: settings,
                        rssParser: rssParser,
                        readArticlesManager: readArticlesManager
                    )

                    SettingsButton()

                    #if DEBUG
                    DebugSection(
                        settings: settings,
                        rssParser: rssParser,
                        showWelcome: $showWelcome
                    )
                    #endif
                }
                .onChange(of: navigationPath) { _, newPath in
                    // Returned to the home screen: put the category the user
                    // came back from back under their eyes, instead of the top.
                    guard newPath.isEmpty else { return }
                    // Sources or categories may have changed in the settings.
                    Task { await rssParser.refreshIfSelectionChanged() }
                    guard let categoryId = lastVisitedCategoryId else { return }
                    proxy.scrollTo("category_\(categoryId)", anchor: .center)
                }
            }
            .navigationDestination(for: HomeRoute.self, destination: destination)
            .listStyle(.plain)
            .refreshable {
                // Manual refresh always fetches, regardless of cache age.
                await rssParser.fetchAllFeeds(force: true)
            }
            .task {
                // Before the welcome screen is done, nobody has asked for anything.
                guard !ProcessInfo.processInfo.isRunningInPreview, !settings.isFirstLaunch else { return }
                // Show the last known articles first, then refresh behind them.
                await rssParser.loadCachedContent()
                await rssParser.fetchAllFeeds()
            }
            .onAppear {
                // Only check first launch once, not every time the view appears
                if !hasCheckedFirstLaunch {
                    showWelcome = settings.isFirstLaunch
                    hasCheckedFirstLaunch = true
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active, hasCheckedFirstLaunch, !showWelcome,
                   !ProcessInfo.processInfo.isRunningInPreview {
                    Task {
                        // Throttled: a wrist-raise within the validity window is a no-op.
                        await rssParser.fetchAllFeeds()
                    }
                }
            }
            .onReceive(timer) { time in
                currentTime = time
            }
            .sheet(isPresented: $showWelcome) {
                // Also reached when the screen is closed without a choice; the
                // defaults apply then.
                Task { await rssParser.fetchAllFeeds(force: true) }
            } content: {
                OnboardingView(settings: settings) {
                    showWelcome = false
                }
            }
            .alert(String(localized: "Fehler beim Laden"), isPresented: .init(
                get: { rssParser.state.error != nil },
                set: { if !$0 { rssParser.resetState() } }
            )) {
                Button(String(localized: "OK"), role: .cancel) {
                    rssParser.resetState()
                }
                Button(String(localized: "Erneut versuchen")) {
                    Task {
                        await rssParser.fetchAllFeeds(force: true)
                    }
                }
            } message: {
                if let error = rssParser.state.error {
                    Text(error.localizedDescription)
                    if let recovery = error.recoverySuggestion {
                        Text(recovery)
                    }
                }
            }
        }
        .environment(\.isOffline, rssParser.isOffline)
        .environment(\.checkConnection, ConnectionCheck(parser: rssParser))
    }

    @ViewBuilder
    private func destination(for route: HomeRoute) -> some View {
        switch route {
        case .allHeadlines:
            NewsCategoryView(
                title: String(localized: "Alle Schlagzeilen"),
                headlines: rssParser.headlines,
                showsSource: true,
                showsUnreadFirst: true,
                readArticlesManager: readArticlesManager,
                articleLoader: articleLoader
            )
            .onAppear { lastVisitedCategoryId = nil }
        case .category(let categoryId):
            if let category = NewsCategory.byId[categoryId] {
                NewsCategoryView(
                    title: category.title,
                    headlines: rssParser.items(for: categoryId).map {
                        Headline(item: $0, sourceId: category.sourceId)
                    },
                    readArticlesManager: readArticlesManager,
                    articleLoader: articleLoader
                )
                .onAppear { lastVisitedCategoryId = categoryId }
            }
        case .settings:
            SettingsView(settings: settings)
        }
    }
}

private struct SettingsButton: View {
    var body: some View {
        NavigationLink(value: HomeRoute.settings) {
            Image(systemName: "gear")
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .accessibilityIdentifier("settingsButton")
    }
}

#if DEBUG
private struct DebugSection: View {
    let settings: Settings
    let rssParser: RSSFeedParser
    @Binding var showWelcome: Bool
    
    var body: some View {
        Section {
            Button {
                Settings.resetAllSettings()
                settings.resetToDefaults()
                settings.resetFirstLaunch()
                rssParser.reset()
                showWelcome = true
            } label: {
                Text(String(localized: "Reset App State"))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .buttonStyle(.bordered)
            .listRowInsets(EdgeInsets(top: 4, leading: 15, bottom: 4, trailing: 15))
        }
        .listRowBackground(Color.clear)
    }
}
#endif

private struct HeaderView: View {
    let lastUpdate: Date?
    let currentTime: Date
    @ObservedObject var rssParser: RSSFeedParser
    @ObservedObject var prefetcher: ArticlePrefetcher
    
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text("Swiss News")
                    .font(.title3)
                    .fontWeight(.bold)
                    .accessibilityIdentifier("appHeader")
                // The only sign of saving. Beside the title, where nothing
                // moves when it comes and goes.
                if prefetcher.isSaving {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                        .accessibilityLabel(Text("Artikel werden offline gespeichert"))
                }
            }
            if rssParser.state.isLoading {
                Text("Wird aktualisiert...")
                    .font(.caption2)
                    .foregroundColor(.gray)
            } else if rssParser.isOffline, let lastUpdate {
                Text("Offline – Stand \(timeAgoText(from: lastUpdate, relativeTo: currentTime))")
                    .font(.caption2)
                    .foregroundColor(.orange)
            } else if rssParser.isOffline {
                Text("Offline")
                    .font(.caption2)
                    .foregroundColor(.orange)
            } else if let lastUpdate = lastUpdate {
                Text("Updated: \(timeAgoText(from: lastUpdate, relativeTo: currentTime))")
                    .font(.caption2)
                    .foregroundColor(.gray)
            }
        }
        // The list below must not jump when the status gets longer or shorter.
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: -20, leading: 15, bottom: -8, trailing: 15))
    }
}

extension ProcessInfo {
    /// True when the process is running inside an Xcode SwiftUI preview.
    var isRunningInPreview: Bool {
        environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }
}

#Preview {
    ContentView()
}
