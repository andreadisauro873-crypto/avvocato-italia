import SwiftUI
import LexCore

enum Impostazioni {
    static let chiavePatrono = "patrono"

    static func calendario(patrono citta: String) -> CalendarioFestivo {
        CalendarioFestivo(patrono: Patrono.elenco.first { $0.citta == citta })
    }
}

struct ImpostazioniView: View {
    @AppStorage(Impostazioni.chiavePatrono) private var patrono = ""

    var body: some View {
        Form {
            Picker("Santo patrono del foro", selection: $patrono) {
                Text("Nessuno").tag("")
                ForEach(Patrono.elenco) { p in
                    Text("\(p.citta) (\(p.giorno)/\(p.mese))").tag(p.citta)
                }
            }
            Text("Il giorno del patrono vale come festivo nel calcolo dei termini, per gli uffici di quella città.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Divider()
            Text("Lex Pro conserva le scadenze solo su questo Mac. Nessun dato dello studio viene inviato.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 460)
    }
}
