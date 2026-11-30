import Foundation
import Security

/// Conserva la chiave Lex Pro nel Portachiavi del Mac, non in chiaro.
enum Portachiavi {
    private static let servizio = "it.avvocatoitalia.lexpro"
    static let lexPro = "chiave-lex-pro"
    /// Chiave API personale per l'assistente (Claude di Anthropic).
    static let assistente = "chiave-anthropic"

    static func leggi(_ account: String = lexPro) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servizio,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var risultato: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &risultato) == errSecSuccess,
              let dati = risultato as? Data else { return nil }
        return String(data: dati, encoding: .utf8)
    }

    static func salva(_ chiave: String, account: String = lexPro) {
        cancella(account)
        let attributi: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servizio,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            kSecValueData as String: Data(chiave.utf8),
        ]
        SecItemAdd(attributi as CFDictionary, nil)
    }

    static func cancella(_ account: String = lexPro) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servizio,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
