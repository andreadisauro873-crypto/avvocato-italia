import XCTest
@testable import LexCore

final class AssistenteTests: XCTestCase {
    func testCorpoRichiesta() throws {
        let pdf = Data("%PDF-1.4 prova".utf8)
        let m = ProtocolloClaude.Messaggio(ruolo: .user, testo: "Riassumi",
                                           allegati: [.init(nome: "atto.pdf", pdf: pdf), .init(nome: "nota.txt", testo: "testo")])
        let c = ProtocolloClaude.corpo(modello: "claude-opus-5-5", sistema: "S", messaggi: [m], profondita: "medium")
        XCTAssertEqual(c["model"] as? String, "claude-opus-5-5")
        XCTAssertEqual(c["stream"] as? Bool, true)
        XCTAssertEqual(c["fallbacks"] as? String, "default")
        XCTAssertNil(c["temperature"])
        XCTAssertNil(c["thinking"])
        XCTAssertEqual((c["output_config"] as? [String: String])?["effort"], "medium")
        // Deve essere JSON valido.
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: c))
        let messaggi = try XCTUnwrap(c["messages"] as? [[String: Any]])
        let blocchi = try XCTUnwrap(messaggi[0]["content"] as? [[String: Any]])
        XCTAssertEqual(blocchi.map { $0["type"] as? String }, ["document", "document", "text"])
        let fonte = try XCTUnwrap(blocchi[0]["source"] as? [String: String])
        XCTAssertEqual(fonte["media_type"], "application/pdf")
        XCTAssertEqual(fonte["data"], pdf.base64EncodedString())
        XCTAssertEqual((blocchi[1]["source"] as? [String: String])?["type"], "text")
    }

    func testSenzaRiserva() {
        let c = ProtocolloClaude.corpo(modello: "m", sistema: "", messaggi: [.init(ruolo: .user, testo: "x")],
                                       profondita: "low", riserva: false)
        XCTAssertNil(c["fallbacks"])
        XCTAssertNil(ProtocolloClaude.intestazioni(chiave: "k", riserva: false)["anthropic-beta"])
        XCTAssertEqual(ProtocolloClaude.intestazioni(chiave: "k")["anthropic-beta"], ProtocolloClaude.betaRiserva)
    }

    func testMessaggiVuotiEsclusi() {
        let c = ProtocolloClaude.corpo(modello: "m", sistema: "", messaggi: [
            .init(ruolo: .user, testo: "Ciao"), .init(ruolo: .assistant, testo: ""), .init(ruolo: .user, testo: "Ancora"),
        ], profondita: "low")
        XCTAssertEqual((c["messages"] as? [[String: Any]])?.count, 2)
    }

    func testStream() {
        XCTAssertNil(ProtocolloClaude.interpreta(riga: "event: content_block_delta"))
        XCTAssertNil(ProtocolloClaude.interpreta(riga: ""))
        XCTAssertEqual(ProtocolloClaude.interpreta(riga: #"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Buon"}}"#),
                       .testo("Buon"))
        XCTAssertNil(ProtocolloClaude.interpreta(riga: #"data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"..."}}"#))
        XCTAssertEqual(ProtocolloClaude.interpreta(riga: #"data: {"type":"message_delta","delta":{"stop_reason":"refusal"},"usage":{"output_tokens":3}}"#),
                       .fine(motivo: "refusal"))
        XCTAssertEqual(ProtocolloClaude.interpreta(riga: #"data: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#),
                       .errore(tipo: "overloaded_error", messaggio: "Overloaded"))
    }

    func testErrori() {
        let credito = ProtocolloClaude.ErroreAPI(stato: 400, corpo: Data(#"{"type":"error","error":{"type":"invalid_request_error","message":"Your credit balance is too low to access the Anthropic API."}}"#.utf8))
        XCTAssertTrue(credito.creditoEsaurito)
        XCTAssertTrue(credito.spiegazione.contains("credito"))
        let modello = ProtocolloClaude.ErroreAPI(stato: 404, corpo: Data(#"{"type":"error","error":{"type":"not_found_error","message":"model: claude-opus-5-5"}}"#.utf8))
        XCTAssertTrue(modello.modelloNonDisponibile)
        let chiave = ProtocolloClaude.ErroreAPI(stato: 401, corpo: Data(#"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#.utf8))
        XCTAssertTrue(chiave.spiegazione.contains("chiave"))
        XCTAssertFalse(chiave.modelloNonDisponibile)
    }

    func testRispostaNonStream() {
        let r = ProtocolloClaude.testo(risposta: Data(#"{"content":[{"type":"thinking","thinking":""},{"type":"text","text":"pronto"}],"stop_reason":"end_turn"}"#.utf8))
        XCTAssertEqual(r?.testo, "pronto")
        XCTAssertEqual(r?.motivo, "end_turn")
    }

    func testRisposteDimostrative() {
        XCTAssertTrue(RisposteDimostrative.risposta(per: "Riassumi i documenti").contains("Riassunto"))
        XCTAssertTrue(RisposteDimostrative.risposta(per: "Prepara una bozza di diffida").contains("costituzione in mora"))
        XCTAssertTrue(RisposteDimostrative.risposta(per: "Scrivi una lettera al cliente").contains("Gentile Cliente"))
        XCTAssertTrue(RisposteDimostrative.risposta(per: "qualcosa").contains(RisposteDimostrative.avvertenza))
    }
}
