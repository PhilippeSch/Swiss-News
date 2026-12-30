import SwiftUI

/// All sources, each leading to its categories.
struct SourceSettingsView: View {
    @ObservedObject var settings: Settings

    var body: some View {
        List {
            ForEach(SourceSection.sections(for: Set(NewsLanguage.allCases))) { section in
                Section {
                    ForEach(section.sources) { source in
                        NavigationLink {
                            SourceDetailView(settings: settings, source: source)
                        } label: {
                            HStack {
                                SourceLabel(source: source)
                                Spacer()
                                if settings.selectedSources.contains(source.id) {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.accentColor)
                                        .accessibilityLabel(Text("Aktiv"))
                                }
                            }
                        }
                        .accessibilityIdentifier("sourceRow_\(source.id)")
                    }
                } header: {
                    Text(section.title)
                }
            }
            PaywallNote()
        }
        .navigationTitle(String(localized: "Quellen"))
    }
}

/// Switches one source and its categories on or off.
private struct SourceDetailView: View {
    @ObservedObject var settings: Settings
    let source: NewsSource

    private var isEnabled: Bool {
        settings.selectedSources.contains(source.id)
    }

    var body: some View {
        let categoriesByGroup = Dictionary(
            grouping: NewsCategory.categories(forSource: source.id), by: \.group
        )

        List {
            Toggle("Quelle anzeigen", isOn: Binding(
                get: { isEnabled },
                set: { settings.setSource(source.id, enabled: $0) }
            ))
            // Without any source the home screen would be empty.
            .disabled(isEnabled && settings.selectedSources.count == 1)
            .accessibilityIdentifier("sourceEnabled")

            if isEnabled {
                ForEach(settings.categoryOrder) { group in
                    if let categories = categoriesByGroup[group] {
                        Section(header: Text(group.title)) {
                            ForEach(categories) { category in
                                Toggle(category.title, isOn: Binding(
                                    get: { settings.selectedCategories.contains(category.id) },
                                    set: { isSelected in
                                        if isSelected {
                                            settings.selectedCategories.insert(category.id)
                                        } else {
                                            settings.selectedCategories.remove(category.id)
                                        }
                                    }
                                ))
                                .accessibilityIdentifier("categoryToggle_\(category.id)")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(source.name)
    }
}
