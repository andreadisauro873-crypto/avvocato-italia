import SwiftUI
import LexCore

struct CalcolatoriView: View {
    enum Tipo: String, CaseIterable, Identifiable {
        case contributo, interessi, compensi
        var id: String { rawValue }
        var titolo: String {
            switch self {
            case .contributo: return "Contributo unificato"
            case .interessi: return "Interessi legali"
            case .compensi: return "Compensi"
            }
        }
    }

    @State private var tipo = Tipo.contributo

    var body: some View {
        VStack(spacing: 0) {
            Picker("Calcolatore", selection: $tipo) {
                ForEach(Tipo.allCases) { Text($0.titolo).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 480)
            .padding(12)
            Divider()
            switch tipo {
            case .contributo: ContributoUnificatoView()
            case .interessi: InteressiLegaliView()
            case .compensi: CompensiView()
            }
        }
        .navigationTitle("Calcolatori")
    }
}

// MARK: Formati

extension Decimal {
    var euro: String {
        formatted(.currency(code: "EUR").locale(Locale(identifier: "it_IT")))
    }
    var percentuale: String {
        (self as NSDecimalNumber).doubleValue.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "it_IT"))) + "%"
    }
}

private let formatoEuro = Decimal.FormatStyle.Currency(code: "EUR").locale(Locale(identifier: "it_IT"))

// MARK: Contributo unificato

struct ContributoUnificatoView: View {
    @State private var valore: Decimal = 10_000
    @State private var indeterminabile = false
    @State private var grado = ContributoUnificato.Grado.primoGrado

    private var risultato: ContributoUnificato.Risultato {
        ContributoUnificato.calcola(valore: indeterminabile ? nil : valore, grado: grado)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Form {
                Section("Causa") {
                    TextField("Valore della causa", value: $valore, format: formatoEuro)
                        .disabled(indeterminabile)
                    Toggle("Valore indeterminabile", isOn: $indeterminabile)
                    Picker("Grado", selection: $grado) {
                        ForEach(ContributoUnificato.Grado.allCases) { Text($0.nome).tag($0) }
                    }
                    .pickerStyle(.radioGroup)
                }
                Section("Scaglioni (art. 13 d.P.R. 115/2002)") {
                    ForEach(Array(ContributoUnificato.scaglioni.enumerated()), id: \.offset) { _, s in
                        LabeledContent(s.descrizione, value: s.importo.euro)
                            .fontWeight(s.descrizione == risultato.scaglione ? .bold : .regular)
                            .foregroundStyle(s.descrizione == risultato.scaglione ? Color.accentColor : Color.primary)
                    }
                    LabeledContent("Valore indeterminabile", value: ContributoUnificato.indeterminabile.euro)
                        .fontWeight(indeterminabile ? .bold : .regular)
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 380, idealWidth: 440, maxWidth: 520)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("CONTRIBUTO UNIFICATO")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                        Text(risultato.contributo.euro)
                            .font(.system(size: 38, weight: .semibold, design: .serif))
                            .contentTransition(.numericText())
                            .animation(.snappy, value: risultato.contributo)
                            .textSelection(.enabled)
                        Text("più \(ContributoUnificato.anticipazioneForfettaria.euro) di anticipazione forfettaria (marca da bollo, art. 30 d.P.R. 115/2002)")
                            .foregroundStyle(.secondary)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Come ci arriva Lex").font(.headline)
                        Text("1. Scaglione: \(risultato.scaglione), importo base \(risultato.base.euro).")
                        Text("2. \(grado.nome): \(risultato.regola)")
                        Text("3. Totale da versare: \((risultato.contributo + ContributoUnificato.anticipazioneForfettaria).euro).")
                            .fontWeight(.semibold)
                    }
                    .textSelection(.enabled)

                    Button("Copia l'importo") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(risultato.contributo.euro, forType: .string)
                    }

                    Text("Importi del processo civile ordinario. Riti speciali (lavoro, famiglia, esecuzioni, cautelari, giudice di pace) ed esenzioni hanno regole proprie: verificate sempre gli importi aggiornati prima del deposito.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(28)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

// MARK: Interessi legali

struct InteressiLegaliView: View {
    @State private var capitale: Decimal = 10_000
    @State private var dal = Calendar.current.date(byAdding: .year, value: -2, to: .now) ?? .now
    @State private var al = Date.now
    @State private var tassi = InteressiLegali.tassi

    private var risultato: InteressiLegali.Risultato {
        InteressiLegali.calcola(capitale: capitale, dal: Giorno(dal), al: Giorno(al), tassi: tassi)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Form {
                Section("Credito") {
                    TextField("Capitale", value: $capitale, format: formatoEuro)
                    DatePicker("Dal (esclusa)", selection: $dal, displayedComponents: .date)
                    DatePicker("Al (inclusa)", selection: $al, displayedComponents: .date)
                    HStack {
                        Button("1 anno fa") { dal = Calendar.current.date(byAdding: .year, value: -1, to: al) ?? dal }
                        Button("3 anni fa") { dal = Calendar.current.date(byAdding: .year, value: -3, to: al) ?? dal }
                        Button("Fino a oggi") { al = .now }
                    }
                    .buttonStyle(.link)
                }
                Section("Tassi annui (art. 1284 c.c.)") {
                    ForEach($tassi, id: \.anno) { $t in
                        LabeledContent(String(t.anno)) {
                            TextField("Tasso", value: $t.percentuale, format: .number.precision(.fractionLength(0...2)))
                                .frame(width: 70)
                                .multilineTextAlignment(.trailing)
                            Text("%")
                        }
                    }
                    Button("Ripristina i tassi") { tassi = InteressiLegali.tassi }
                        .buttonStyle(.link)
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 380, idealWidth: 440, maxWidth: 520)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("INTERESSI LEGALI")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                        Text(risultato.interessi.euro)
                            .font(.system(size: 38, weight: .semibold, design: .serif))
                            .contentTransition(.numericText())
                            .animation(.snappy, value: risultato.interessi)
                            .textSelection(.enabled)
                        Text("Capitale più interessi: \(risultato.totale.euro)")
                            .foregroundStyle(.secondary)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

                    if risultato.periodi.isEmpty {
                        Text("La data finale deve venire dopo quella iniziale.").foregroundStyle(.secondary)
                    } else {
                        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                            GridRow {
                                Text("Periodo")
                                Text("Giorni")
                                Text("Tasso")
                                Text("Interessi")
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            Divider()
                            ForEach(risultato.periodi) { p in
                                GridRow {
                                    Text("\(p.dal.testo) – \(p.al.testo)")
                                    Text("\(p.giorni)").monospacedDigit()
                                    HStack(spacing: 4) {
                                        Text(p.percentuale.percentuale)
                                        if p.provvisorio {
                                            Image(systemName: "exclamationmark.triangle.fill")
                                                .foregroundStyle(.orange)
                                                .help("Tasso non in tabella: inserite quello del decreto")
                                        }
                                    }
                                    Text(p.interessi.euro).monospacedDigit()
                                }
                            }
                        }
                        .textSelection(.enabled)
                    }

                    if !risultato.anniSenzaTasso.isEmpty {
                        Label("Per il \(risultato.anniSenzaTasso.map { String($0) }.joined(separator: ", ")) manca il tasso in tabella: Lex ha usato l'ultimo noto. Aggiungetelo appena esce il decreto.",
                              systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }

                    Button("Copia il prospetto") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(prospetto, forType: .string)
                    }
                    .disabled(risultato.periodi.isEmpty)

                    Text("Interessi semplici, senza capitalizzazione, calcolati anno per anno al tasso legale. Per gli interessi moratori delle transazioni commerciali (d.lgs. 231/2002) o dopo la domanda giudiziale (art. 1284, comma 4, c.c.) il tasso è diverso.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(28)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var prospetto: String {
        var righe = ["Interessi legali su \(capitale.euro) dal \(Giorno(dal).testo) al \(Giorno(al).testo)"]
        for p in risultato.periodi {
            righe.append("\(p.dal.testo) – \(p.al.testo): \(p.giorni) giorni al \(p.percentuale.percentuale) = \(p.interessi.euro)")
        }
        righe.append("Totale interessi: \(risultato.interessi.euro)")
        righe.append("Capitale più interessi: \(risultato.totale.euro)")
        return righe.joined(separator: "\n")
    }
}
