import Foundation
import EventKit
import UserNotifications

/// Calendario del Mac e notifiche per le scadenze.
@MainActor
enum Promemoria {
    private static let negozio = EKEventStore()

    enum Errore: LocalizedError {
        case accessoNegato
        var errorDescription: String? {
            "Lex Pro non ha il permesso di scrivere nel Calendario. Potete darlo in Impostazioni di Sistema › Privacy e sicurezza › Calendari."
        }
    }

    /// Aggiunge la scadenza al Calendario come evento di tutto il giorno, con avviso tre giorni prima.
    static func aggiungiAlCalendario(_ scadenza: Scadenza) async throws -> String {
        let concesso = try await negozio.requestWriteOnlyAccessToEvents()
        guard concesso else { throw Errore.accessoNegato }
        let evento = EKEvent(eventStore: negozio)
        evento.title = scadenza.pratica.isEmpty ? scadenza.titolo : "\(scadenza.titolo) · \(scadenza.pratica)"
        evento.notes = scadenza.note.isEmpty ? "Creato da Lex Pro" : scadenza.note
        evento.isAllDay = true
        evento.startDate = scadenza.data
        evento.endDate = scadenza.data
        evento.calendar = negozio.defaultCalendarForNewEvents
        evento.addAlarm(EKAlarm(relativeOffset: -3 * 24 * 3600))
        try negozio.save(evento, span: .thisEvent)
        return evento.eventIdentifier ?? ""
    }

    /// Notifiche alle 9 di mattina: tre giorni prima e il giorno stesso.
    static func programmaNotifiche(_ scadenza: Scadenza) async {
        let centro = UNUserNotificationCenter.current()
        guard (try? await centro.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let base = scadenza.codice
        cancellaNotifiche(idBase: base)
        for (giorniPrima, testo) in [(3, "Scade tra 3 giorni"), (0, "Scade oggi")] {
            guard let quando = Calendar.current.date(byAdding: .day, value: -giorniPrima, to: scadenza.data)
            else { continue }
            var componenti = Calendar.current.dateComponents([.year, .month, .day], from: quando)
            componenti.hour = 9
            guard let data = Calendar.current.date(from: componenti), data > .now else { continue }
            let contenuto = UNMutableNotificationContent()
            contenuto.title = scadenza.titolo
            contenuto.body = scadenza.pratica.isEmpty ? testo : "\(testo) · \(scadenza.pratica)"
            contenuto.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: componenti, repeats: false)
            try? await centro.add(UNNotificationRequest(identifier: "\(base)-\(giorniPrima)", content: contenuto, trigger: trigger))
        }
    }

    static func cancellaNotifiche(per scadenza: Scadenza) {
        cancellaNotifiche(idBase: scadenza.codice)
    }

    private static func cancellaNotifiche(idBase: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["\(idBase)-3", "\(idBase)-0"])
    }
}
