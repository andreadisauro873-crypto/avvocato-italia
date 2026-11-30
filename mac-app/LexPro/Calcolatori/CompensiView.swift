import SwiftUI
import LexCore

/// Compensi giudiziali secondo i parametri del d.m. 55/2014, con prospetto di parcella.
struct CompensiView: View {
    @State private var giudizio = CompensiForensi.Giudizio.tribunale
    @State private var valore: Decimal = 15_000
    @State private var fasi: Set<CompensiForensi.Fase> = Set(CompensiForensi.Fase.allCases)
    /// Variazione rispetto al valore medio, in percentuale (negativa = riduzione).
    @State private var variazione: Double = 0
    @State private var speseEsenti: Decimal = 0
    @State private var ritenuta = true
    @State private var copiato = false

    private var scaglione: Int? { CompensiForensi.scaglione(per: valore) }

    private func importo(_ f: CompensiForensi.Fase) -> Decimal {
        guard let s = scaglione else { return 0 }
        let medio = CompensiForensi.medio(giudizio, f, scaglione: s)
        let limite = f == .istruttoria ? -70.0 : -50.0
        let v = max(variazione, limite)
        var r = medio * Decimal(100 + v) / 100
        var arrotondato = Decimal()
        NSDecimalRound(&arrotondato, &r, 2, .plain)
        return arrotondato
    }

    private var compenso: Decimal {
        CompensiForensi.Fase.allCases.filter { fasi.contains($0) }.reduce(0) { $0 + importo($1) }
    }

    private var parcella: CompensiForensi.Parcella {
        CompensiForensi.parcella(.init(compenso: compenso, speseEsenti: speseEsenti, ritenuta: ritenuta))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Form {
                Picker("Giudizio", selection: $giudizio) {
                    ForEach(CompensiForensi.Giudizio.allCases) { Text($0.nome).tag($0) }
                }
                TextField("Valore della causa", value: $valore, format: .currency(code: "EUR").locale(Locale(identifier: "it_IT")))
                if let s = scaglione {
                    LabeledContent("Scaglione", value: CompensiForensi.nomiScaglioni[s])
                } else {
                    Text("Oltre 520.000 € le tabelle prevedono aumenti propri: calcolo non disponibile.")
                        .foregroundStyle(.orange).font(.callout)
                }
                Section("Fasi svolte") {
                    ForEach(CompensiForensi.Fase.allCases) { f in
                        Toggle(isOn: Binding(get: { fasi.contains(f) },
                                             set: { if $0 { fasi.insert(f) } else { fasi.remove(f) } })) {
                            HStack {
                                Text(f.nome)
                                Spacer()
                                Text(importo(f).euro).monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Rispetto al valore medio") {
                    Slider(value: $variazione, in: -70...80, step: 5) {
                        Text(variazione == 0 ? "Medio" : (variazione > 0 ? "+" : "") + "\(Int(variazione))%")
                            .monospacedDigit()
                    }
                    Text("Art. 4, comma 1, d.m. 55/2014: diminuzione fino al 50% (fino al 70% per la fase istruttoria), aumento di regola fino all'80%.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Parcella") {
                    TextField("Spese esenti (es. contributo unificato)", value: $speseEsenti,
                              format: .currency(code: "EUR").locale(Locale(identifier: "it_IT")))
                    Toggle("Cliente sostituto d'imposta (ritenuta 20%)", isOn: $ritenuta)
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 380, maxWidth: 520)

            VStack(alignment: .leading, spacing: 14) {
                Text("Totale compensi").font(.headline).foregroundStyle(.secondary)
                Text(compenso.euro)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy, value: compenso)
                ProspettoParcella(p: parcella)
                Button(copiato ? "Copiato" : "Copia il prospetto") {
                    var righe = ["Compensi — \(giudizio.nome), valore \(valore.euro)"]
                    for f in CompensiForensi.Fase.allCases where fasi.contains(f) {
                        righe.append("\(f.nome): \(importo(f).euro)")
                    }
                    righe += ProspettoParcella.righe(parcella).map { "\($0.0): \($0.1.euro)" }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(righe.joined(separator: "\n"), forType: .string)
                    copiato = true
                }
                Text("Valori medi delle tabelle del d.m. 55/2014 come aggiornate dal d.m. 147/2022. Rimborso forfettario spese generali 15% (art. 2 d.m. 55/2014), contributo integrativo C.P.A. 4%, IVA 22%.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onChange(of: compenso) { copiato = false }
    }
}
