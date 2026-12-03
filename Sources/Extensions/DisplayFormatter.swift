import Foundation

/// Formatierung von Preisen, Distanzen und Countdowns (deutsches Format).
enum DisplayFormatter {
    private static let pricePerLiter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "de_DE")
        formatter.currencyCode = "EUR"
        formatter.minimumFractionDigits = 3
        formatter.maximumFractionDigits = 3
        return formatter
    }()

    private static let radiusKm: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "de_DE")
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 1
        return formatter
    }()

    /// Literpreis, z. B. „1,899 €".
    static func pricePerLiterString(_ decimal: Decimal) -> String {
        pricePerLiter.string(from: NSDecimalNumber(decimal: decimal)) ?? "\(decimal)"
    }

    /// Verbleibende Sekunden eines Cooldowns als „m:ss", z. B. 9:47.
    static func countdownString(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// Distanz mit einer Nachkommastelle, z. B. „5,5 km".
    static func radiusKmString(_ value: Double) -> String {
        (radiusKm.string(from: NSNumber(value: value)) ?? "\(value)") + " km"
    }

    /// Rückt JSON für die Anzeige ein, indem ausschließlich Leerraum eingefügt
    /// wird – Werte und Feldreihenfolge bleiben wie empfangen. Ein Umweg über
    /// `JSONSerialization` machte aus 1.729 z. B. 1.7290000000000001. Was
    /// kein JSON ist, kommt unverändert zurück.
    static func indentedJSON(_ text: String) -> String {
        guard (try? JSONSerialization.jsonObject(with: Data(text.utf8))) != nil else { return text }

        var result = String.UnicodeScalarView()
        var depth = 0
        var inString = false
        var escaped = false
        // Nach „{“/„[“ erst umbrechen, wenn etwas folgt – leere bleiben „[]“.
        var justOpened = false

        func newline() {
            result.append("\n")
            result.append(contentsOf: String(repeating: "  ", count: depth).unicodeScalars)
        }

        for scalar in text.unicodeScalars {
            if inString {
                result.append(scalar)
                if escaped {
                    escaped = false
                } else if scalar == "\\" {
                    escaped = true
                } else if scalar == "\"" {
                    inString = false
                }
                continue
            }
            if scalar.properties.isWhitespace { continue }

            if scalar == "}" || scalar == "]" {
                depth -= 1
                if !justOpened { newline() }
                justOpened = false
                result.append(scalar)
                continue
            }
            if justOpened {
                newline()
                justOpened = false
            }
            result.append(scalar)
            switch scalar {
            case "{", "[":
                depth += 1
                justOpened = true
            case ",":
                newline()
            case ":":
                result.append(" ")
            case "\"":
                inString = true
            default:
                break
            }
        }
        return String(result)
    }
}
