import Foundation
import UserNotifications

/// Mitteilungen nach Abfragen an Tankerkönig (lokal über `UserNotifications`,
/// ein Entitlement ist dafür nicht nötig).
enum NotificationService {
    private static let presenter = ForegroundPresenter()

    /// Einmal beim Start aufrufen.
    static func configure() {
        UNUserNotificationCenter.current().delegate = presenter
    }

    /// Fragt macOS nach der Erlaubnis; der Dialog erscheint nur beim ersten
    /// Mal, danach gilt die damalige Antwort bzw. die Systemeinstellung.
    static func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
    }

    static func isAuthorizationDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// Meldet eine erfolgte Abfrage, sofern Mitteilungen eingeschaltet sind.
    /// Der Text enthält bewusst weder API-Schlüssel noch Standort.
    static func notifyQuery(url: URL, failed: Bool) async {
        guard NotificationsEnabledStore.get() else { return }

        let kind = url.lastPathComponent == "list.php" ? "Umkreissuche" : "Preisabfrage"
        let content = UNMutableNotificationContent()
        content.title = "Tankerkönig-Abfrage"
        content.body = failed
            ? "\(kind) ist fehlgeschlagen: keine Verbindung."
            : "\(kind) wurde ausgeführt."

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            NSLog("Spritty: Mitteilung nicht angezeigt: %@", error.localizedDescription)
        }
    }
}

/// Ohne diesen Delegate unterdrückt macOS das Banner, solange Spritty selbst
/// die aktive App ist (z. B. bei offenem Einstellungsfenster).
private final class ForegroundPresenter: NSObject, UNUserNotificationCenterDelegate, Sendable {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
