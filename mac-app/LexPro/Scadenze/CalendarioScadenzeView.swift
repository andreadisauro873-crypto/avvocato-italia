import SwiftUI
import SwiftData
import LexCore

/// Vista a mese dello scadenzario, con festivi e sospensione feriale.
struct CalendarioScadenzeView: View {
    let scadenze: [Scadenza]
    let modifica: (Scadenza) -> Void

    @AppStorage(Impostazioni.chiavePatrono) private var patrono = ""
    @State private var anno = Giorno(.now).anno
    @State private var mese = Giorno(.now).mese
    @State private var scelto: Giorno? = Giorno(.now)
    @State private var nuovaIl: DataScelta?

    struct DataScelta: Identifiable {
        let giorno: Giorno
        var id: String { giorno.description }
    }

    private var calendario: CalendarioFestivo { Impostazioni.calendario(patrono: patrono) }
    private var oggi: Giorno { Giorno(.now) }

    private var perGiorno: [Giorno: [Scadenza]] {
        Dictionary(grouping: scadenze, by: \.giorno)
    }

    /// Le caselle del mese, a partire dal lunedì; `nil` per quelle vuote.
    private var caselle: [Giorno?] {
        let primo = Giorno(anno, mese, 1)
        let vuote = Array<Giorno?>(repeating: nil, count: primo.giornoDellaSettimana - 1)
        let giorni = (1...Giorno.giorniNelMese(anno: anno, mese: mese)).map { Optional(Giorno(anno, mese, $0)) }
        return vuote + giorni
    }

    var body: some View {
        VStack(spacing: 0) {
            intestazione
            Divider()
            griglia
                .padding(10)
            Divider()
            dettaglioGiorno
                .frame(height: 170)
        }
        .sheet(item: $nuovaIl) { d in
            ModificaScadenzaView(scadenza: nil, dataIniziale: d.giorno.data())
        }
    }

    private var intestazione: some View {
        HStack {
            Text("\(Giorno.nomiMesi[mese - 1].capitalizzata) \(String(anno))")
                .font(.title2.weight(.semibold))
            Spacer()
            Button { sposta(-1) } label: { Image(systemName: "chevron.left") }
                .keyboardShortcut(.leftArrow, modifiers: [.command])
            Button("Oggi") {
                anno = oggi.anno; mese = oggi.mese; scelto = oggi
            }
            Button { sposta(1) } label: { Image(systemName: "chevron.right") }
                .keyboardShortcut(.rightArrow, modifiers: [.command])
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var griglia: some View {
        let colonne = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        return LazyVGrid(columns: colonne, spacing: 6) {
            ForEach(["Lun", "Mar", "Mer", "Gio", "Ven", "Sab", "Dom"], id: \.self) { g in
                Text(g).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            ForEach(Array(caselle.enumerated()), id: \.offset) { _, g in
                if let g {
                    casella(g)
                } else {
                    Color.clear.frame(height: 74)
                }
            }
        }
    }

    private func casella(_ g: Giorno) -> some View {
        let elenco = perGiorno[g] ?? []
        let festivo = calendario.isFestivo(g) || g.isDomenica
        let feriale = g.mese == 8
        let selezionato = g == scelto
        return VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("\(g.giorno)")
                    .font(.callout.weight(g == oggi ? .bold : .regular))
                    .foregroundStyle(g == oggi ? Color.white : (festivo ? Color.red : Color.primary))
                    .padding(.horizontal, 5)
                    .background(g == oggi ? Color.accentColor : Color.clear, in: Capsule())
                Spacer(minLength: 0)
            }
            ForEach(elenco.prefix(2)) { s in
                Text(s.titolo)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(colore(s).opacity(0.2), in: RoundedRectangle(cornerRadius: 3))
                    .strikethrough(s.completata)
            }
            if elenco.count > 2 {
                Text("+\(elenco.count - 2)").font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(5)
        .frame(height: 74)
        .frame(maxWidth: .infinity)
        .background(feriale ? Color.yellow.opacity(0.08) : Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(selezionato ? Color.accentColor : Color.clear, lineWidth: 2))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { nuovaIl = DataScelta(giorno: g) }
        .onTapGesture { scelto = g }
        .help(calendario.motivo(g) ?? (feriale ? "Sospensione feriale dei termini" : ""))
    }

    private func colore(_ s: Scadenza) -> Color {
        if s.completata { return .gray }
        if s.giorniMancanti < 0 { return .red }
        return s.isUrgente ? .orange : .accentColor
    }

    @ViewBuilder
    private var dettaglioGiorno: some View {
        if let g = scelto {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(g.testoEsteso.capitalizzata).font(.headline)
                    if let m = calendario.motivo(g) {
                        Text(m).font(.caption).foregroundStyle(.red)
                    } else if g.mese == 8 {
                        Text("Sospensione feriale").font(.caption).foregroundStyle(.orange)
                    }
                    Spacer()
                    Button {
                        nuovaIl = DataScelta(giorno: g)
                    } label: {
                        Label("Nuova scadenza", systemImage: "plus")
                    }
                }
                let elenco = perGiorno[g] ?? []
                if elenco.isEmpty {
                    Text("Nessuna scadenza. Doppio clic su un giorno per aggiungerne una.")
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(elenco) { s in
                                HStack {
                                    Circle().fill(colore(s)).frame(width: 8, height: 8)
                                    Text(s.titolo).strikethrough(s.completata)
                                    if !s.pratica.isEmpty {
                                        Text("· \(s.pratica)").foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("Modifica") { modifica(s) }.buttonStyle(.link)
                                }
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
        } else {
            Text("Scegliete un giorno.").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func sposta(_ n: Int) {
        let g = Giorno(anno, mese, 1).aggiungendo(mesi: n)
        withAnimation(.snappy) {
            anno = g.anno
            mese = g.mese
        }
    }
}
