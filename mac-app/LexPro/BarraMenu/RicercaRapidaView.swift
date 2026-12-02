import SwiftUI
import LexCore

/// Finestrella dalla barra dei menu: si apre una norma senza cercare la finestra principale.
struct RicercaRapidaView: View {
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.openWindow) private var apriFinestra
    @Environment(\.openURL) private var apriURL
    @Environment(Cronometro.self) private var cronometro
    @State private var testo = ""

    private var riferimento: Normattiva.Riferimento? { Normattiva.interpreta(testo) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Es. art. 2059 c.c.", text: $testo)
                .textFieldStyle(.roundedBorder)
                .onSubmit { if let r = riferimento { apriURL(r.url) } }

            if let r = riferimento {
                Text(r.titolo).font(.headline)
                HStack {
                    Button("Apri in Lex Pro") {
                        navigazione.normaDaAprire = testo
                        navigazione.sezione = .norme
                        apriFinestra(id: "principale")
                        NSApp.activate(ignoringOtherApps: true)
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Apri nel browser") { apriURL(r.url) }
                }
            } else {
                Text("Scrivete un articolo e il codice per aprirlo su Normattiva.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if cronometro.attivo || cronometro.trascorso() > 0 {
                Divider()
                TimelineView(.periodic(from: .now, by: 1)) { contesto in
                    HStack {
                        Image(systemName: "stopwatch").foregroundStyle(cronometro.attivo ? Color.green : Color.secondary)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(cronometro.pratica.isEmpty ? "Cronometro" : cronometro.pratica).font(.callout.weight(.semibold))
                            Text(Attivita.durataTesto(cronometro.trascorso(al: contesto.date)) + (cronometro.attivo ? "" : " · in pausa"))
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(cronometro.attivo ? "Pausa" : "Riprendi") {
                            if cronometro.attivo { cronometro.pausa() } else { cronometro.avvia() }
                        }
                    }
                }
            }

            Divider()
            HStack {
                Button("Calcola un termine…") {
                    navigazione.sezione = .termini
                    apriFinestra(id: "principale")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Esci") { NSApp.terminate(nil) }
            }
            .buttonStyle(.link)
        }
        .padding(16)
        .frame(width: 340)
    }
}
