import SwiftUI

/// Two short steps on the first launch: languages, then sources. Categories
/// start with sensible defaults and are refined later in the settings.
struct OnboardingView: View {
    let settings: Settings
    let onCompletion: () -> Void
    @State private var selection: SourceSelection

    init(settings: Settings, onCompletion: @escaping () -> Void) {
        self.settings = settings
        self.onCompletion = onCompletion
        _selection = State(initialValue: SourceSelection(language: .preferred()))
    }

    var body: some View {
        NavigationStack {
            List {
                VStack(spacing: 6) {
                    Text("Willkommen bei Swiss News 👋")
                        .font(.headline)
                    Text("In welchen Sprachen möchtest du News lesen?")
                        .font(.caption)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)

                ForEach(NewsLanguage.allCases) { language in
                    Toggle(language.nativeName, isOn: Binding(
                        get: { selection.languages.contains(language) },
                        set: { _ in selection.toggle(language) }
                    ))
                    .accessibilityIdentifier("language_\(language.rawValue)")
                }

                NavigationLink {
                    OnboardingSourcesView(selection: $selection) {
                        settings.apply(sources: selection.sources)
                        settings.isFirstLaunch = false
                        onCompletion()
                    }
                } label: {
                    Text("Weiter")
                        .frame(maxWidth: .infinity)
                }
                .disabled(selection.languages.isEmpty)
                .accessibilityIdentifier("onboardingContinue")
            }
            .navigationTitle(String(localized: "Sprachen"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct OnboardingSourcesView: View {
    @Binding var selection: SourceSelection
    let onDone: () -> Void

    var body: some View {
        List {
            Text("Wähle deine Quellen. Kategorien kannst du später in den Einstellungen anpassen.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)

            ForEach(SourceSection.sections(for: selection.languages)) { section in
                Section {
                    ForEach(section.sources) { source in
                        Toggle(isOn: Binding(
                            get: { selection.sources.contains(source.id) },
                            set: { _ in selection.toggle(sourceId: source.id) }
                        )) {
                            SourceLabel(source: source)
                        }
                        .accessibilityIdentifier("source_\(source.id)")
                    }
                } header: {
                    Text(section.title)
                }
            }

            PaywallNote()

            Button(action: onDone) {
                Text("Fertig")
                    .frame(maxWidth: .infinity)
            }
            .disabled(selection.sources.isEmpty)
            .accessibilityIdentifier("onboardingDone")
        }
        .navigationTitle(String(localized: "Quellen"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Sources as listed for picking: per language the national titles, followed
/// by the regional ones.
struct SourceSection: Identifiable {
    let id: String
    let title: String
    let sources: [NewsSource]

    static func sections(for languages: Set<NewsLanguage>) -> [SourceSection] {
        var sections: [SourceSection] = []

        for language in NewsLanguage.allCases where languages.contains(language) {
            let sources = NewsSource.available.filter { $0.language == language }
            let regional = sources.filter(\.isRegional)
            sections.append(SourceSection(
                id: language.rawValue,
                title: language.nativeName,
                sources: sources.filter { !$0.isRegional }
            ))
            if !regional.isEmpty {
                sections.append(SourceSection(
                    id: "\(language.rawValue)_regional",
                    title: "\(language.nativeName) – \(String(localized: "Regional"))",
                    sources: regional
                ))
            }
        }
        return sections
    }
}

struct SourceLabel: View {
    let source: NewsSource

    var body: some View {
        HStack(spacing: 6) {
            SourceBadgeView(sourceId: source.id)
            Text(verbatim: source.name)
                .minimumScaleFactor(Constants.UI.minimumScale)
            if source.hasPaywall {
                Image(systemName: "lock.fill")
                    .font(.caption2)
                    .foregroundColor(.gray)
            }
        }
        // The logo repeats the name, so read out the name alone.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            source.hasPaywall ? "\(source.name), \(String(localized: "Teilweise mit Abo"))" : source.name
        )
    }
}

/// Explains the lock shown next to some sources.
struct PaywallNote: View {
    var body: some View {
        Text("\(Image(systemName: "lock.fill")) Viele Artikel nur mit Abo. Die App zeigt dann Titel und Anriss.")
            .font(.caption2)
            .foregroundColor(.gray)
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("paywallNote")
    }
}

#Preview {
    OnboardingView(settings: Settings()) {}
}
