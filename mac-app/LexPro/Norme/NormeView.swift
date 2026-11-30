import SwiftUI
import WebKit
import LexCore

struct NormeView: View {
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.openURL) private var apriURL

    @State private var ricerca = ""
    @State private var aperto: Normattiva.Riferimento?
    @State private var nonTrovato = false

    // Ricerca di un atto per estremi
    @State private var tipo = Normattiva.TipoAtto.legge
    @State private var numero = ""
    @State private var dataAtto = Date.now
    @State private var articolo = ""

    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Es. art. 2059 c.c.", text: $ricerca)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(cerca)
                    if nonTrovato {
                        Text("Non riconosciuto. Scrivete l'articolo e il codice, per esempio \"art. 155 c.p.c.\", oppure usate la ricerca per estremi.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                GroupBox("Per estremi") {
                    Form {
                        Picker("Tipo", selection: $tipo) {
                            ForEach(Normattiva.TipoAtto.allCases) { Text($0.nome).tag($0) }
                        }
                        TextField("Numero", text: $numero)
                        DatePicker("Data", selection: $dataAtto, displayedComponents: .date)
                        TextField("Articolo (facoltativo)", text: $articolo)
                        Button("Apri") {
                            aperto = Normattiva.atto(tipo, numero: numero, data: Giorno(dataAtto),
                                                     articolo: articolo.isEmpty ? nil : articolo)
                        }
                        .disabled(numero.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(4)
                }

                Text("Codici").font(.headline)
                List(Normattiva.codici) { c in
                    Button {
                        aperto = Normattiva.articolo(nil, codice: c.sigla)
                    } label: {
                        HStack {
                            Text(c.nome)
                            Spacer()
                            Text(c.sigla).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.inset)
            }
            .padding(16)
            .frame(minWidth: 300, idealWidth: 340, maxWidth: 420)

            Group {
                if let aperto {
                    VStack(spacing: 0) {
                        HStack {
                            Text(aperto.titolo).font(.headline).lineLimit(1)
                            Spacer()
                            Button("Copia link") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(aperto.url.absoluteString, forType: .string)
                            }
                            Button("Apri nel browser") { apriURL(aperto.url) }
                        }
                        .padding(10)
                        if let avvertenza = aperto.avvertenza {
                            Label(avvertenza, systemImage: "info.circle")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.bottom, 8)
                        }
                        Divider()
                        PaginaWeb(url: aperto.url)
                    }
                } else {
                    ContentUnavailableView("Cercate una norma",
                                           systemImage: "book.closed",
                                           description: Text("Il testo arriva da Normattiva, la banca dati ufficiale dello Stato."))
                }
            }
            .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Norme")
        .onAppear(perform: apriRichiesta)
        .onChange(of: navigazione.normaDaAprire) { apriRichiesta() }
    }

    private func cerca() {
        if let r = Normattiva.interpreta(ricerca) {
            aperto = r
            nonTrovato = false
        } else {
            nonTrovato = !ricerca.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    private func apriRichiesta() {
        guard let testo = navigazione.normaDaAprire else { return }
        ricerca = testo
        navigazione.normaDaAprire = nil
        cerca()
    }
}

/// Mostra una pagina web dentro l'app.
struct PaginaWeb: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> WKWebView {
        let vista = WKWebView()
        vista.load(URLRequest(url: url))
        return vista
    }

    func updateNSView(_ vista: WKWebView, context: Context) {
        if vista.url?.absoluteString != url.absoluteString && context.coordinator.ultimo != url {
            context.coordinator.ultimo = url
            vista.load(URLRequest(url: url))
        }
    }

    func makeCoordinator() -> Coordinatore { Coordinatore(ultimo: url) }

    final class Coordinatore {
        var ultimo: URL
        init(ultimo: URL) { self.ultimo = ultimo }
    }
}
