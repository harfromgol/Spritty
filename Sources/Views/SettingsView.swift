import SwiftUI
import ServiceManagement

/// Einstellungsfenster: Liste der Abschnitte links, Inhalt rechts – analog zu
/// den Systemeinstellungen (Aufbau wie in FuhrparkDesktop).
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(StationSearchViewModel.self) private var searchViewModel
    @State private var selection: SettingsSection = .about

    /// `List(selection:)` erwartet eine optionale Bindung; ein `nil` von der
    /// Liste (Klick ins Leere) fällt auf den ersten Abschnitt zurück.
    private var selectionBinding: Binding<SettingsSection?> {
        Binding(
            get: { selection },
            set: { selection = $0 ?? .about }
        )
    }

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                List(selection: selectionBinding) {
                    ForEach(SettingsSection.allCases) { section in
                        Label(section.title, systemImage: section.systemImage)
                            .tag(section)
                    }
                }
                .listStyle(.sidebar)
                .frame(width: 180)

                Divider()

                ScrollView {
                    content(for: selection)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(20)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("Einstellungen")
            .navigationSubtitle(AppVariant.windowSubtitle)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { finish() }
                }
            }
        }
        .frame(width: 640, height: 420)
    }

    @ViewBuilder
    private func content(for section: SettingsSection) -> some View {
        switch section {
        case .general:
            GeneralSettingsSection()
        case .fuelPrices:
            FuelPricesSettingsSection()
        case .about:
            AboutSettingsSection()
        case .logging:
            LoggingSettingsSection()
        }
    }

    /// Speichert den Schlüssel (falls gültig) – ein offenes Auswahlfenster
    /// lädt daraufhin selbstständig neu (siehe `StationSearchViewModel.savedKey`).
    private func finish() {
        searchViewModel.saveKeyIfValid()
        dismiss()
    }
}

/// Sektion „Allgemein": Erscheinungsbild, Start bei der Anmeldung und
/// Mitteilungen.
private struct GeneralSettingsSection: View {
    @Environment(AppearanceSettings.self) private var appearance
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var launchError: String?
    @State private var notificationsOn = NotificationsEnabledStore.get()
    /// In macOS verweigert oder nachträglich entzogen.
    @State private var notificationsDenied = false
    @State private var notificationError: String?

    var body: some View {
        @Bindable var appearance = appearance
        VStack(alignment: .leading, spacing: 10) {
            Text("Erscheinungsbild")
                .font(.headline)
            Text("Legt fest, ob Spritty hell, dunkel oder wie das System erscheint.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Picker("Erscheinungsbild", selection: $appearance.mode) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 320)

            Divider()
                .padding(.vertical, 4)

            Text("Anmeldung")
                .font(.headline)
            Text("Spritty startet automatisch, sobald du dich an deinem Mac anmeldest.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Toggle("App bei Anmeldung starten", isOn: launchBinding)
                .toggleStyle(.switch)

            if let launchError {
                Text(launchError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
                .padding(.vertical, 4)

            Text("Mitteilungen")
                .font(.headline)
            Text("Zeigt nach jeder Abfrage bei Tankerkönig eine Mitteilung an.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Toggle("Mitteilungen", isOn: notificationBinding)
                .toggleStyle(.switch)

            if notificationsDenied {
                Text("macOS erlaubt Spritty derzeit keine Mitteilungen.")
                    .font(.caption)
                    .foregroundStyle(.red)
                Button("Systemeinstellungen öffnen", action: openNotificationSettings)
            }

            if let notificationError {
                Text(notificationError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
        .task { notificationsDenied = await NotificationService.isAuthorizationDenied() }
        // Rückkehr aus den Systemeinstellungen: Zustand neu lesen.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { notificationsDenied = await NotificationService.isAuthorizationDenied() }
        }
    }

    /// Eingeschaltet wird nur mit Erlaubnis von macOS, sonst springt der
    /// Schalter zurück.
    private var notificationBinding: Binding<Bool> {
        Binding(
            get: { notificationsOn },
            set: { isOn in
                notificationsOn = isOn
                notificationError = nil
                guard isOn else {
                    NotificationsEnabledStore.set(false)
                    return
                }
                Task { await enableNotifications() }
            }
        )
    }

    private func enableNotifications() async {
        var granted = false
        do {
            granted = try await NotificationService.requestAuthorization()
        } catch {
            notificationError = "Mitteilungen konnten nicht aktiviert werden: \(error.localizedDescription)"
        }
        notificationsDenied = await NotificationService.isAuthorizationDenied()
        // Inzwischen wieder ausgeschaltet? Dann bleibt es dabei.
        guard notificationsOn else { return }
        notificationsOn = granted
        NotificationsEnabledStore.set(granted)
    }

    private func openNotificationSettings() {
        let address = "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id="
            + (Bundle.main.bundleIdentifier ?? "")
        if let url = URL(string: address) {
            NSWorkspace.shared.open(url)
        }
    }

    /// Schaltet den Anmeldeobjekt-Eintrag über `SMAppService` – der
    /// tatsächliche Systemzustand bleibt maßgeblich, bei einem Fehler springt
    /// der Schalter zurück.
    private var launchBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin },
            set: { isOn in
                do {
                    if isOn {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                    launchError = nil
                } catch {
                    launchError = "Die Einstellung konnte nicht geändert werden: \(error.localizedDescription)"
                }
                launchAtLogin = SMAppService.mainApp.status == .enabled
            }
        )
    }
}

/// Sektion „Spritpreise": Tankerkönig-API-Schlüssel und Suchradius.
private struct FuelPricesSettingsSection: View {
    @Environment(StationSearchViewModel.self) private var vm

    var body: some View {
        @Bindable var vm = vm
        VStack(alignment: .leading, spacing: 10) {
            Text("Tankerkönig-API-Schlüssel")
                .font(.headline)
            Text("Wird für die Umkreissuche nach Spritpreisen in der Nähe benötigt.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            APIKeyField(text: $vm.apiKey)

            Divider()
                .padding(.vertical, 4)

            Text("Suchradius")
                .font(.headline)
            Text("Wie weit die Umkreissuche nach Tankstellen reicht.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 6) {
                Slider(value: $vm.searchRadiusKm, in: 1...25, step: 0.5) {
                    Text("Suchradius")
                } minimumValueLabel: {
                    Text("1 km")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } maximumValueLabel: {
                    Text("25 km")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .labelsHidden()

                Text(DisplayFormatter.radiusKmString(vm.searchRadiusKm))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }
}

/// Textfeld mit Live-Validierung wie `ValidatedField` in FuhrparkDesktop:
/// grüner Rahmen bei gültigem Schlüssel (UUID), roter bei ungültigem,
/// neutral solange leer.
private struct APIKeyField: View {
    @Binding var text: String

    private var isValid: Bool { UUID(uuidString: text) != nil }

    private var borderColor: Color {
        if text.isEmpty { return Color.secondary.opacity(0.35) }
        return isValid ? .green : .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("API-Schlüssel")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("API-Schlüssel", text: $text)
                .textFieldStyle(.plain)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(borderColor, lineWidth: 1.5)
                )
                .onChange(of: text) { _, newValue in
                    let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed != newValue { text = trimmed }
                }

            Text("API-Schlüssel (UUID), z. B. 474e5046-deaf-4f9b-9a32-9797b778f047")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}

/// Sektion „Info": Version und Datenquelle.
private struct AboutSettingsSection: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(AppVariant.appName)
                .font(.headline)
            Text("Version \(version)")
                .font(.callout)
                .foregroundStyle(.secondary)
            Text("Zeigt die Preise ausgewählter Tankstellen in der Menüleiste an.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TankerkoenigAttributionView()
        }
    }
}

/// Abschnitte im Einstellungsfenster.
enum SettingsSection: String, CaseIterable, Identifiable {
    case about
    case general
    case fuelPrices
    case logging

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "Allgemein"
        case .fuelPrices: return "Tankerkönig"
        case .about: return "Info"
        case .logging: return "Logging"
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "gearshape"
        case .fuelPrices: return "fuelpump.circle"
        case .about: return "info.circle"
        case .logging: return "doc.text.magnifyingglass"
        }
    }
}
