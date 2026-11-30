import XCTest
@testable import LexCore

final class FirmeTests: XCTestCase {
    func file(_ nome: String) throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: nome, withExtension: nil, subdirectory: "Firme"))
        return try Data(contentsOf: url)
    }

    var ca: [Data] {
        get throws {
            let pem = String(decoding: try file("ca.pem"), as: UTF8.self)
            let b64 = pem.components(separatedBy: "\n").filter { !$0.hasPrefix("-----") }.joined()
            return [try XCTUnwrap(Data(base64Encoded: b64))]
        }
    }

    func testCAdESValida() throws {
        let r = VerificaFirme.verifica(try file("atto.pdf.p7m"), nome: "atto.pdf.p7m", certificatori: try ca)
        XCTAssertEqual(r.strati.count, 1)
        XCTAssertEqual(r.strati[0].formato, .cades)
        let f = try XCTUnwrap(r.firme.first)
        XCTAssertEqual(f.certificato?.titolare, "ROSSI MARIO")
        XCTAssertEqual(f.certificato?.codiceFiscale, "RSSMRA80A01H501U")
        XCTAssertEqual(f.certificato?.qualificato, true)
        XCTAssertEqual(f.certificato?.dispositivoSicuro, true)
        XCTAssertEqual(f.certificato?.nonRipudio, true)
        XCTAssertEqual(f.certificato?.organizzazione, nil)
        XCTAssertEqual(f.algoritmoImpronta, "SHA-256")
        XCTAssertTrue(f.cades)
        XCTAssertNotNil(f.dataDichiarata)
        XCTAssertEqual(f.integra, true)
        XCTAssertEqual(f.certificatoreRiconosciuto, true)
        XCTAssertEqual(r.stato, .valida)
        XCTAssertEqual(r.nomeDocumento, "atto.pdf")
        XCTAssertEqual(r.documento, try file("atto.pdf"))
    }

    func testCertificatoreSconosciuto() throws {
        let r = VerificaFirme.verifica(try file("atto.pdf.p7m"), nome: "atto.pdf.p7m")
        XCTAssertEqual(r.firme.first?.integra, true)
        XCTAssertEqual(r.stato, .integra)
    }

    func testCAdESManomessa() throws {
        let r = VerificaFirme.verifica(try file("manomesso.pdf.p7m"), nome: "manomesso.pdf.p7m", certificatori: try ca)
        XCTAssertEqual(r.firme.first?.integra, false)
        XCTAssertEqual(r.stato, .nonValida)
    }

    func testDoppiaBusta() throws {
        let r = VerificaFirme.verifica(try file("atto.pdf.p7m.p7m"), nome: "atto.pdf.p7m.p7m", certificatori: try ca)
        XCTAssertEqual(r.strati.count, 2)
        XCTAssertEqual(r.firme.count, 2)
        XCTAssertEqual(r.nomeDocumento, "atto.pdf")
        XCTAssertEqual(r.documento, try file("atto.pdf"))
        XCTAssertEqual(r.stato, .valida)
    }

    func testPAdES() throws {
        let r = VerificaFirme.verifica(try file("comparsa-firmata.pdf"), nome: "comparsa-firmata.pdf", certificatori: try ca)
        XCTAssertEqual(r.strati.first?.formato, .pades)
        let f = try XCTUnwrap(r.firme.first)
        XCTAssertEqual(f.integra, true)
        XCTAssertEqual(f.certificato?.codiceFiscale, "RSSMRA80A01H501U")
        XCTAssertTrue(r.strati[0].avvisi.isEmpty)
        XCTAssertEqual(r.stato, .valida)
    }

    func testPAdESModificatoDopo() throws {
        let r = VerificaFirme.verifica(try file("comparsa-modificata.pdf"), nome: "comparsa-modificata.pdf", certificatori: try ca)
        XCTAssertEqual(r.firme.first?.integra, true)
        XCTAssertFalse(r.strati[0].avvisi.isEmpty)
    }

    func testPDFNonFirmato() throws {
        let r = VerificaFirme.verifica(try file("atto.pdf"), nome: "atto.pdf")
        XCTAssertFalse(r.firmato)
        XCTAssertNil(r.stato)
    }

    func testTSD() throws {
        let r = VerificaFirme.verifica(try file("atto.pdf.p7m.tsd"), nome: "atto.pdf.p7m.tsd", certificatori: try ca)
        XCTAssertEqual(r.strati.map(\.formato), [.marcaTemporale, .cades])
        let m = try XCTUnwrap(r.strati[0].marche.first)
        XCTAssertEqual(m.corrisponde, true)
        XCTAssertEqual(m.integra, true)
        XCTAssertEqual(m.ente, "TSA di Prova")
        XCTAssertEqual(r.nomeDocumento, "atto.pdf")
        XCTAssertEqual(r.stato, .valida)
    }

    func testM7M() throws {
        let r = VerificaFirme.verifica(try file("atto.pdf.m7m"), nome: "atto.pdf.m7m", certificatori: try ca)
        XCTAssertEqual(r.strati.map(\.formato), [.m7m, .cades])
        XCTAssertEqual(r.strati[0].marche.first?.corrisponde, true)
        XCTAssertEqual(r.nomeDocumento, "atto.pdf")
    }

    func testMarcaSeparata() throws {
        let r = VerificaFirme.verifica(try file("atto.pdf.tsr"), nome: "atto.pdf.tsr")
        XCTAssertEqual(r.strati.first?.formato, .marcaSeparata)
        XCTAssertNotNil(r.strati.first?.marche.first?.data)
    }

    func testXAdES() throws {
        let r = VerificaFirme.verifica(try file("nota.xml"), nome: "nota.xml")
        XCTAssertEqual(r.strati.first?.formato, .xades)
        let f = try XCTUnwrap(r.firme.first)
        XCTAssertEqual(f.certificato?.titolare, "ROSSI MARIO")
        XCTAssertNotNil(f.dataDichiarata)
        XCTAssertNil(f.integra)
        XCTAssertEqual(r.stato, .nonVerificabile)
    }

    func testBase64() throws {
        let b64 = try file("atto.pdf.p7m").base64EncodedData(options: .lineLength76Characters)
        let r = VerificaFirme.verifica(b64, nome: "atto.pdf.p7m")
        XCTAssertEqual(r.firme.first?.integra, true)
    }
}
