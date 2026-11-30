import SwiftUI

/// Mostrata nelle sezioni Pro quando sul Mac non c'è una chiave Lex Pro attiva.
struct ServeLexProView: View {
    @Environment(AccountLexPro.self) private var account
    let funzione: String
    let descrizione: String

    var body: some View {
        ContentUnavailableView {
            Label(funzione, systemImage: "lock.shield")
        } description: {
            Text(descrizione)
        } actions: {
            Button {
                account.attivaDimostrazione()
            } label: {
                Label("Prova subito con dati di esempio", systemImage: "play.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            SettingsLink {
                Text("Ho una chiave Lex Pro")
            }
            Text("Per provare potete anche scrivere la chiave DEMO in Impostazioni › Lex Pro.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}
