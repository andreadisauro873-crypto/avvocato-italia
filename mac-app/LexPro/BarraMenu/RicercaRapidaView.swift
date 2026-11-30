import SwiftUI
import LexCore

/// Finestrella dalla barra dei menu: si apre una norma senza cercare la finestra principale.
struct RicercaRapidaView: View {
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.openWindow) private var apriFinestra
    @Environment(\.openURL) private var apriURL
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
