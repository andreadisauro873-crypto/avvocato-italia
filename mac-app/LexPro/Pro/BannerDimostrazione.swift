import SwiftUI

/// Striscia in cima a Sentenze e Verifica quando l'app usa i dati di esempio.
struct BannerDimostrazione: View {
    @Environment(AccountLexPro.self) private var account

    var body: some View {
        if account.dimostrativo {
            HStack(spacing: 10) {
                Image(systemName: "play.circle.fill").foregroundStyle(.white)
                Text("Modalità dimostrativa: dati di esempio, non è l'archivio completo.")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white)
                Spacer()
                Button("Esci") { account.esci() }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Color.purple.gradient)
        }
    }
}
