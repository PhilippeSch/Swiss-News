import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: Settings
    
    var body: some View {
        Form {
            sourcesSection
            timeFilterSection
            offlineSection
            versionSection
        }
        .navigationTitle(String(localized: "Einstellungen"))
    }
    
    private var sourcesSection: some View {
        NavigationLink {
            SourceSettingsView(settings: settings)
        } label: {
            Label(String(localized: "Quellen & Kategorien"), systemImage: "newspaper")
        }
        .accessibilityIdentifier("sourcesButton")
    }
    
    private var timeFilterSection: some View {
        Section(header: Text("Artikel Filter")) {
            Picker(String(localized: "Zeitraum"), selection: $settings.cutoffHours) {
                Text("Keine Limite").tag(0.0)
                Text("24 Stunden").tag(24.0)
                Text("48 Stunden").tag(48.0)
                Text("72 Stunden").tag(72.0)
            }
            .accessibilityIdentifier("timeFilterPicker")
        }
    }
    
    private var offlineSection: some View {
        Section {
            Toggle(String(localized: "Offline lesen"), isOn: $settings.savesArticlesOffline)
                .accessibilityIdentifier("offlineToggle")
        } footer: {
            Text("Speichert die Artikeltexte nach dem Aktualisieren, ohne Bilder.")
        }
    }
    
    private var versionSection: some View {
        Section {
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
            let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
            
            Text("Version \(version) (\(build))")
                .font(.footnote)
                .foregroundColor(.gray)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }
} 
