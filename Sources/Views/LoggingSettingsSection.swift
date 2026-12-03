import SwiftUI

/// Sektion „Logging“: gespeicherte Tankerkönig-Abfragen ansehen, ihre Anzahl
/// begrenzen und alle löschen.
struct LoggingSettingsSection: View {
    @State private var log = RequestLog.shared
    @State private var confirmDelete = false
    @State private var shownEntry: RequestLogEntry?
    /// Eingabe im Zahlenfeld, bis sie übernommen wird.
    @State private var countText = String(RequestLog.shared.maxEntries)
    @FocusState private var countFocused: Bool

    var body: some View {
        @Bindable var log = log
        VStack(alignment: .leading, spacing: 10) {
            Text("Gespeicherte Einträge")
                .font(.headline)
            Text("Wie viele Abfragen aufbewahrt werden (1–100). Ältere werden gelöscht. Die Einträge enthalten API-Schlüssel und Standort im Klartext.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                // Zahlenfeld statt Slider: Der Wert gilt erst nach der
                // Eingabetaste bzw. beim Verlassen des Felds – ein Ziehen
                // (oder Tippen) würde sonst unterwegs schon Einträge löschen.
                TextField("Anzahl", text: $countText)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 56)
                    .focused($countFocused)
                    .onSubmit(commitCount)
                    .onChange(of: countFocused) { _, focused in
                        if !focused { commitCount() }
                    }
                Stepper("Anzahl", value: $log.maxEntries, in: RequestLog.entryRange)
                    .labelsHidden()

                Spacer()

                Button("Alle Logs löschen", systemImage: "trash", role: .destructive) {
                    confirmDelete = true
                }
                .disabled(log.entries.isEmpty)
                .confirmationDialog("Alle Logs löschen?", isPresented: $confirmDelete) {
                    Button("Löschen", role: .destructive) { log.deleteAll() }
                    Button("Abbrechen", role: .cancel) {}
                } message: {
                    Text("Alle gespeicherten Abfragen werden unwiderruflich entfernt.")
                }
            }

            Divider()
                .padding(.vertical, 4)

            Text("Abfragen (\(log.entries.count))")
                .font(.headline)

            if log.entries.isEmpty {
                Text("Noch keine Abfragen.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(log.entries) { entry in
                        Button {
                            shownEntry = entry
                        } label: {
                            RequestLogRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                        .pointerStyle(.link)
                        Divider()
                    }
                }
            }
        }
        .sheet(item: $shownEntry) { entry in
            RequestLogDetailView(entry: entry)
        }
        .onChange(of: log.maxEntries) { _, count in countText = String(count) }
        // „Fertig“ oder ein Abschnittswechsel nimmt dem Feld nicht unbedingt
        // vorher den Fokus.
        .onDisappear(perform: commitCount)
    }

    /// Übernimmt die Eingabe und zeigt danach den tatsächlich geltenden, auf
    /// 1–100 begrenzten Wert; Unlesbares wird verworfen.
    private func commitCount() {
        if let count = Int(countText.trimmingCharacters(in: .whitespaces)) {
            log.maxEntries = count
        }
        countText = String(log.maxEntries)
    }
}

private extension RequestLogEntry {
    var dateText: String {
        date.formatted(
            .dateTime.day(.twoDigits).month(.twoDigits).year()
                .hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).second(.twoDigits)
                .locale(Locale(identifier: "de_DE"))
        )
    }

    var statusText: String {
        if let errorMessage { return errorMessage }
        guard let statusCode else { return "–" }
        return "HTTP \(statusCode)"
    }
}

/// Eine Zeile der Liste: Zeitpunkt, Methode und Ergebnis.
private struct RequestLogRow: View {
    let entry: RequestLogEntry

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.dateText)
                    .font(.subheadline.monospacedDigit())
                Text("\(entry.endpoint) · \(entry.statusText)")
                    .font(.caption)
                    .foregroundStyle(entry.errorMessage == nil ? Color.secondary : Color.red)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

/// Request und Response eines Eintrags, markier- und kopierbar.
private struct RequestLogDetailView: View {
    @Environment(\.dismiss) private var dismiss

    let entry: RequestLogEntry

    /// Nur für die Anzeige eingerückt; gespeichert bleibt der Rohtext.
    private var responseText: String {
        guard let body = entry.responseBody else { return entry.errorMessage ?? "" }
        return DisplayFormatter.indentedJSON(body)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(entry.dateText) · \(entry.statusText)")
                .font(.headline)
                .lineLimit(2)

            Text("Request")
                .font(.subheadline.bold())
            textBox("GET \(entry.requestURL)")
                .frame(height: 70)

            Text("Response")
                .font(.subheadline.bold())
            textBox(responseText)

            HStack {
                Spacer()
                Button("Schließen") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(16)
        .frame(width: 580, height: 400)
    }

    /// `TextEditor` mit konstanter Bindung: nur lesend, scrollt auch bei
    /// langen Antworten flüssig.
    private func textBox(_ text: String) -> some View {
        TextEditor(text: .constant(text))
            .font(.system(.caption, design: .monospaced))
            .scrollContentBackground(.hidden)
            .padding(6)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8))
    }
}
