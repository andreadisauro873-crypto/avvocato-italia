import SwiftUI
import SwiftData
import LexCore

/// Conflitto di interessi e controlli su codice fiscale, partita IVA e IBAN.
struct StrumentiView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ConflittoView()
                HStack(alignment: .top, spacing: 18) {
                    ControlloCodiceFiscale()
                    VStack(spacing: 18) {
                        ControlloSemplice(titolo: "Partita IVA", icona: "building.2", esempio: "01234567897") {
                            Identificativi.partitaIVA($0).valida
                        } messaggio: { Identificativi.partitaIVA($0).messaggio }
                        ControlloSemplice(titolo: "IBAN", icona: "creditcard", esempio: "IT60 X054 2811 1010 0000 0123 456") {
                            Identificativi.iban($0).valido
                        } messaggio: { Identificativi.iban($0).messaggio }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 1000, alignment: .leading)
        }
        .navigationTitle("Strumenti")
    }
}

/// Cerca un nome tra clienti e controparti di tutte le pratiche, prima di accettare un incarico.
struct ConflittoView: View {
    @Environment(Navigazione.self) private var navigazione
    @Query(sort: \Pratica.nome) private var pratiche: [Pratica]
    @State private var nome = ""

    private struct Riscontro: Identifiable {
        let pratica: Pratica
        let ruolo: String
        var id: String { pratica.nome + ruolo }
    }

    private var riscontri: [Riscontro] {
        let parole = nome.lowercased().split(separator: " ").filter { $0.count >= 3 }
        guard !parole.isEmpty else { return [] }
        return pratiche.flatMap { p -> [Riscontro] in
            var r: [Riscontro] = []
            if parole.allSatisfy({ p.cliente.lowercased().contains($0) }) { r.append(Riscontro(pratica: p, ruolo: "cliente")) }
            if parole.allSatisfy({ p.controparte.lowercased().contains($0) }) { r.append(Riscontro(pratica: p, ruolo: "controparte")) }
            if r.isEmpty, parole.allSatisfy({ p.nome.lowercased().contains($0) || p.note.lowercased().contains($0) }) {
                r.append(Riscontro(pratica: p, ruolo: "citato nella pratica"))
            }
            return r
        }
    }

    var body: some View {
        Riquadro(titolo: "Conflitto di interessi", icona: "person.2.badge.gearshape") {
            Text("Prima di accettare un incarico, scrivete il nome del nuovo cliente e della controparte: Lex li cerca in tutte le pratiche, anche archiviate.")
                .font(.callout).foregroundStyle(.secondary)
            TextField("Nome, cognome o società", text: $nome)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
            let r = riscontri
            if nome.count >= 3 {
                if r.isEmpty {
                    Label("Nessun riscontro nelle \(pratiche.count) pratiche dello studio.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    let controparte = r.contains { $0.ruolo == "controparte" }
                    Label(controparte ? "Attenzione: compare come controparte in una pratica." : "Compare già nelle pratiche dello studio.",
                          systemImage: controparte ? "exclamationmark.triangle.fill" : "info.circle.fill")
                        .foregroundStyle(controparte ? Color.red : Color.orange)
                        .font(.headline)
                    ForEach(r) { x in
                        HStack {
                            Text(x.ruolo.capitalizzata).font(.caption.weight(.bold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background((x.ruolo == "controparte" ? Color.red : Color.orange).opacity(0.18), in: Capsule())
                            Button(x.pratica.nome) {
                                navigazione.praticaDaAprire = x.pratica.nome
                                navigazione.sezione = .pratiche
                            }
                            .buttonStyle(.link)
                            if x.pratica.archiviata { Text("archiviata").font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                }
            }
        }
    }
}

struct ControlloCodiceFiscale: View {
    @State private var cf = ""

    var body: some View {
        let d = Identificativi.codiceFiscale(cf)
        Riquadro(titolo: "Codice fiscale", icona: "person.text.rectangle") {
            TextField("Es. RSSMRA80A01H501U", text: $cf)
                .textFieldStyle(.roundedBorder)
                .font(.system(.title3, design: .monospaced))
            if !cf.isEmpty {
                Label(d.messaggio, systemImage: d.valido ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(d.valido ? Color.green : Color.red)
                if d.valido, let g = d.giorno, let m = d.mese, let a = d.anno {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                        GridRow { Text("Sesso").foregroundStyle(.secondary)
                            Text(d.sesso == "F" ? "Femminile" : "Maschile") }
                        GridRow { Text("Nascita").foregroundStyle(.secondary)
                            Text("\(g) \(Giorno.nomiMesi[m - 1]) '\(String(format: "%02d", a))") }
                        GridRow { Text("Codice del comune").foregroundStyle(.secondary)
                            Text(d.comune ?? "") }
                    }
                    .font(.callout)
                }
            }
        }
    }
}

struct ControlloSemplice: View {
    let titolo: String
    let icona: String
    let esempio: String
    let valido: (String) -> Bool
    let messaggio: (String) -> String
    @State private var testo = ""

    var body: some View {
        Riquadro(titolo: titolo, icona: icona) {
            TextField("Es. \(esempio)", text: $testo)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
            if !testo.isEmpty {
                Label(messaggio(testo), systemImage: valido(testo) ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(valido(testo) ? Color.green : Color.red)
            }
        }
    }
}
