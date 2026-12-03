import Foundation

/// Ein protokollierter Aufruf der Tankerkönig-API – Request und Response
/// unverändert im Klartext, also auch mit API-Schlüssel und Koordinaten.
struct RequestLogEntry: Codable, Identifiable, Sendable {
    let id: UUID
    let date: Date
    /// Vollständige URL des GET-Aufrufs.
    let requestURL: String
    /// `nil`, wenn gar keine Antwort ankam.
    let statusCode: Int?
    /// Rohtext der Antwort.
    let responseBody: String?
    /// Netzwerkfehler, falls der Aufruf selbst scheiterte.
    let errorMessage: String?

    init(
        date: Date,
        requestURL: String,
        statusCode: Int? = nil,
        responseBody: String? = nil,
        errorMessage: String? = nil
    ) {
        self.id = UUID()
        self.date = date
        self.requestURL = requestURL
        self.statusCode = statusCode
        self.responseBody = responseBody
        self.errorMessage = errorMessage
    }

    /// Aufgerufene Methode, z. B. „list.php“.
    var endpoint: String {
        URL(string: requestURL)?.lastPathComponent ?? requestURL
    }
}
