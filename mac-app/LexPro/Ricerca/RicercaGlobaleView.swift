import SwiftUI
import SwiftData
import LexCore

/// Ricerca su tutto (⌘K): sezioni, pratiche, scadenze, norme e azioni rapide.
struct RicercaGlobaleView: View {
    @Environment(\.dismiss) private var chiudi
    @Environment(Navigazione.self) private var navigazione
    @Environment(\.openURL) private var apriURL
    @Query(sort: \Pratica.nome) private var pratiche: [Pratica]
    @Query(sort: \Scadenza.data) private var scadenze: [Scadenza]

    @State private var testo = ""
    @State private var indice = 0
    @FocusState private var attivo: Bool

    struct Voce: Identifiable {
        let id: String
        let gruppo: String
        let titolo: String
        let dettaglio: String
        let icona: String
        let azione: () -> Void
    }

    private var voci: [Voce] {
        let t = testo.trimmingCharacters(in: .whitespaces)
        let f = t.lowercased()
        var r: [Voce] = []

        if let norma = Normattiva.interpreta(t) {
            r.append(Voce(id: "norma", gruppo: "Norma", titolo: norma.titolo, dettaglio: "Apri su Normattiva",
                          icona: "book.closed") {
                navigazione.normaDaAprire = t
                navigazione.sezione = .norme
            })
        }

        for s in Sezione.allCases where f.isEmpty || s.titolo.lowercased().contains(f) || s.descrizione.lowercased().contains(f) {
            r.append(Voce(id: "sez-\(s.rawValue)", gruppo: "Vai a", titolo: s.titolo, dettaglio: s.descrizione,
                          icona: s.icona) { navigazione.sezione = s })
        }

        if !f.isEmpty {
            for p in pratiche where [p.nome, p.cliente, p.controparte, p.numeroRG, p.ufficio].contains(where: { $0.lowercased().contains(f) }) {
                r.append(Voce(id: "pr-\(p.nome)", gruppo: "Pratiche", titolo: p.nome,
                              dettaglio: [p.cliente, p.ufficio].filter { !$0.isEmpty }.joined(separator: " · "),
                              icona: "folder") {
                    navigazione.praticaDaAprire = p.nome
                    navigazione.sezione = .pratiche
                })
            }
            for s in scadenze.prefix(500) where !s.completata && (s.titolo.lowercased().contains(f) || s.pratica.lowercased().contains(f)) {
                r.append(Voce(id: "sc-\(s.codice)", gruppo: "Scadenze", titolo: s.titolo,
                              dettaglio: "\(s.giorno.testo) · \(s.descrizioneDistanza)", icona: "checklist") {
                    navigazione.sezione = .scadenze
                })
            }
            r.append(Voce(id: "cerca-sentenze", gruppo: "Azioni", titolo: "Cerca \"\(t)\" tra le sentenze",
                          dettaglio: "Lex Pro", icona: "text.magnifyingglass") {
                navigazione.sentenzaDaCercare = t
                navigazione.sezione = .sentenze
            })
        }
        r.append(Voce(id: "nuova-scadenza", gruppo: "Azioni", titolo: "Nuova scadenza", dettaglio: "⇧⌘N",
                      icona: "plus.circle") {
            navigazione.praticaPerNuovaScadenza = ""
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { navigazione.mostraNuovaScadenza = true }
        })
        return r
    }

    var body: some View {
        let elenco = voci
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.title3).foregroundStyle(.secondary)
                TextField("Cercate una pratica, una scadenza, \"art. 2043 c.c.\"…", text: $testo)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($attivo)
                    .onSubmit { esegui(elenco) }
                    .onKeyPress(.downArrow) {
                        indice = min(indice + 1, max(elenco.count - 1, 0))
                        return .handled
                    }
                    .onKeyPress(.upArrow) {
                        indice = max(indice - 1, 0)
                        return .handled
                    }
            }
            .padding(16)
            Divider()
            ScrollViewReader { scorri in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(elenco.enumerated()), id: \.element.id) { i, v in
                            if i == 0 || elenco[i - 1].gruppo != v.gruppo {
                                Text(v.gruppo.uppercased())
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 10)
                                    .padding(.top, 8)
                            }
                            riga(v, selezionata: i == indice)
                                .id(v.id)
                                .onTapGesture {
                                    indice = i
                                    esegui(elenco)
                                }
                        }
                    }
                    .padding(8)
                }
                .onChange(of: indice) {
                    if elenco.indices.contains(indice) { scorri.scrollTo(elenco[indice].id) }
                }
            }
            Divider()
            HStack(spacing: 14) {
                Text("↑↓ per scegliere")
                Text("↩ per aprire")
                Text("esc per chiudere")
                Spacer()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .frame(width: 600, height: 440)
        .onAppear { attivo = true }
        .onChange(of: testo) { indice = 0 }
        .onExitCommand { chiudi() }
    }

    private func riga(_ v: Voce, selezionata: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: v.icona)
                .frame(width: 22)
                .foregroundStyle(selezionata ? Color.white : Color.accentColor)
            VStack(alignment: .leading, spacing: 1) {
                Text(v.titolo).font(.body.weight(.medium))
                if !v.dettaglio.isEmpty {
                    Text(v.dettaglio).font(.caption)
                        .foregroundStyle(selezionata ? Color.white.opacity(0.85) : Color.secondary)
                }
            }
            Spacer()
        }
        .foregroundStyle(selezionata ? Color.white : Color.primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(selezionata ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 7))
        .contentShape(Rectangle())
    }

    private func esegui(_ elenco: [Voce]) {
        guard elenco.indices.contains(indice) else { return }
        let v = elenco[indice]
        chiudi()
        v.azione()
    }
}
