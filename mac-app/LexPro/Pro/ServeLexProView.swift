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
            SettingsLink {
                Text("Inserisci la chiave Lex Pro")
            }
            .buttonStyle(.borderedProminent)
            if let sito = URL(string: account.indirizzo) {
                Link("Scopri Lex Pro", destination: sito)
            }
        }
    }
}
