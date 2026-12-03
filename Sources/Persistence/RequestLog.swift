import Foundation
import Observation

/// Protokoll der Tankerkönig-Abfragen, neueste zuerst. Liegt als JSON-Datei
/// in Application Support (im Sandbox-Container) und nicht in den
/// `UserDefaults`: Die Antworten einer Umkreissuche können groß sein, 100
/// Einträge summieren sich auf mehrere MB.
@MainActor
@Observable
final class RequestLog {
    static let shared = RequestLog()

    static let entryRange = 1...100
    private static let defaultMaxEntries = 50
    private static let maxEntriesKey = "requestLogMaxEntries"

    private(set) var entries: [RequestLogEntry] = []

    /// Anzahl der aufbewahrten Einträge. Werte außerhalb von `entryRange`
    /// werden begrenzt; beim Verkleinern wird sofort gekürzt.
    var maxEntries: Int {
        didSet {
            let clamped = Self.clamp(maxEntries)
            if clamped != maxEntries {
                maxEntries = clamped
                return
            }
            UserDefaults.standard.set(maxEntries, forKey: Self.maxEntriesKey)
            if trim() { save() }
        }
    }

    private let fileURL = URL.applicationSupportDirectory.appending(path: "requestlog.json")

    private init() {
        let stored = UserDefaults.standard.object(forKey: Self.maxEntriesKey) as? Int
        maxEntries = Self.clamp(stored ?? Self.defaultMaxEntries)

        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode([RequestLogEntry].self, from: data) {
            entries = saved.sorted { $0.date > $1.date }
        }
    }

    func append(_ entry: RequestLogEntry) {
        entries.append(entry)
        entries.sort { $0.date > $1.date }
        trim()
        save()
    }

    func deleteAll() {
        entries = []
        try? FileManager.default.removeItem(at: fileURL)
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, entryRange.lowerBound), entryRange.upperBound)
    }

    /// `true`, wenn tatsächlich Einträge entfernt wurden.
    @discardableResult
    private func trim() -> Bool {
        guard entries.count > maxEntries else { return false }
        entries.removeLast(entries.count - maxEntries)
        return true
    }

    /// Ein Schreibfehler darf die eigentliche Preisabfrage nicht stören,
    /// deshalb nur ein Eintrag ins System-Log.
    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(entries).write(to: fileURL, options: .atomic)
        } catch {
            NSLog("Spritty: Request-Log nicht gespeichert: %@", error.localizedDescription)
        }
    }
}
