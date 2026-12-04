import Foundation

/// Auskunft darüber, welche Ausgabe der App gerade läuft – die produktive
/// oder der Testbau.
///
/// Debug- und Release-Build tragen unterschiedliche Bundle-IDs (siehe
/// `project.yml`). Da die App sandboxed ist, hängt daran der gesamte
/// Container: eigene UserDefaults, eigenes Request-Log, eigene
/// Berechtigungen. Abgeleitet wird die Unterscheidung deshalb aus der
/// Bundle-ID und nicht aus `#if DEBUG` – sie *ist* der Container.
enum AppVariant {
    /// Läuft gerade der Testbau (eigener Container, nicht die echten Daten)?
    static var isTestContainer: Bool {
        Bundle.main.bundleIdentifier?.hasSuffix(".debug") == true
    }

    static var appName: String {
        isTestContainer ? "Spritty Debug" : "Spritty"
    }

    /// Untertitel der Fenster; leer in der produktiven App.
    static var windowSubtitle: String {
        isTestContainer ? "Testdaten" : ""
    }
}
