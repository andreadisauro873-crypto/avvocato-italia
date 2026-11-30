import XCTest
@testable import LexCore

final class DimostrazioneTests: XCTestCase {
    func testChiaveDemoAccettata() async throws {
        try await ClienteLexPro.dimostrativo().verificaChiave()
    }

    func testRicercaSentenze() async throws {
        let r = try await ClienteLexPro.dimostrativo().cercaArchivio("danno biologico")
        XCTAssertFalse(r.risultati.isEmpty)
        XCTAssertTrue(r.risultati.contains { $0.estremi.contains("184/1986") })
        XCTAssertTrue(r.risultati.first?.estratto?.contains("[") == true)
        XCTAssertEqual(Set(r.risultati.map(\.id)).count, r.risultati.count)
    }

    func testRicercaSenzaCorrispondenzeMostraLArchivio() async throws {
        let r = try await ClienteLexPro.dimostrativo().cercaArchivio("usucapione")
        XCTAssertEqual(r.risultati.count, ServizioDimostrativo.archivio.count)
    }

    func testVerificaDellAttoDiEsempio() async {
        let citazioni = EstrattoreCitazioni.estrai(da: ServizioDimostrativo.attoDiEsempio)
        let esiti = await VerificatoreAtto(cliente: .dimostrativo()).verifica(citazioni)
        let stati = Dictionary(uniqueKeysWithValues: esiti.map { ($0.citazione.titolo, $0.stato) })
        XCTAssertEqual(stati["Corte cost. n. 233/2003"], .corretta)
        XCTAssertEqual(stati["Corte cost. n. 184/1986"], .corretta)
        XCTAssertEqual(stati["Corte cost. n. 999/2019"], .nonTrovata)
        XCTAssertEqual(stati["Cass. civ. Sez. Un. n. 577/2008"], .corretta)
        XCTAssertEqual(stati["Cass. civ. Sez. Un. n. 26972/2008"], .corretta)
        XCTAssertEqual(stati["Decreto legislativo 17 gennaio 2003, n. 5"], .daControllare)
        XCTAssertEqual(stati["Art. 2059 c.c."], .corretta)
        XCTAssertTrue(esiti.contains { $0.stato == .verificaManuale })
    }
}

final class CalcolatoriTests: XCTestCase {
    func testContributoUnificato() {
        XCTAssertEqual(ContributoUnificato.calcola(valore: 1_100, grado: .primoGrado).contributo, 43)
        XCTAssertEqual(ContributoUnificato.calcola(valore: Decimal(string: "1100.01")!, grado: .primoGrado).contributo, 98)
        XCTAssertEqual(ContributoUnificato.calcola(valore: 10_000, grado: .primoGrado).contributo, 237)
        XCTAssertEqual(ContributoUnificato.calcola(valore: 10_000, grado: .appello).contributo, Decimal(string: "355.5")!)
        XCTAssertEqual(ContributoUnificato.calcola(valore: 10_000, grado: .cassazione).contributo, 474)
        XCTAssertEqual(ContributoUnificato.calcola(valore: 10_000, grado: .monitorio).contributo, Decimal(string: "118.5")!)
        XCTAssertEqual(ContributoUnificato.calcola(valore: 1_000_000, grado: .primoGrado).contributo, 1_686)
        XCTAssertEqual(ContributoUnificato.calcola(valore: nil, grado: .primoGrado).contributo, 518)
    }

    func testInteressiAnnoBisestile() {
        let r = InteressiLegali.calcola(capitale: 10_000, dal: Giorno(2023, 12, 31), al: Giorno(2024, 12, 31))
        XCTAssertEqual(r.periodi.count, 1)
        XCTAssertEqual(r.periodi[0].giorni, 366)
        XCTAssertEqual(r.interessi, 250)
    }

    func testInteressiSuDueAnni() {
        let r = InteressiLegali.calcola(capitale: 10_000, dal: Giorno(2023, 6, 30), al: Giorno(2024, 6, 30))
        XCTAssertEqual(r.periodi.map(\.giorni), [184, 182])
        XCTAssertEqual(r.periodi.map(\.interessi), [Decimal(string: "252.05")!, Decimal(string: "124.32")!])
        XCTAssertEqual(r.totale, Decimal(string: "10376.37")!)
        XCTAssertTrue(r.anniSenzaTasso.isEmpty)
    }

    func testAnnoSenzaTassoUsaLUltimo() {
        let r = InteressiLegali.calcola(capitale: 1_000, dal: Giorno(2026, 12, 31), al: Giorno(2027, 12, 31))
        XCTAssertEqual(r.anniSenzaTasso, [2027])
        XCTAssertTrue(r.periodi[0].provvisorio)
        XCTAssertEqual(r.interessi, 16)
    }

    func testTasso2026() {
        let r = InteressiLegali.calcola(capitale: 1_000, dal: Giorno(2025, 12, 31), al: Giorno(2026, 12, 31))
        XCTAssertTrue(r.anniSenzaTasso.isEmpty)
        XCTAssertEqual(r.interessi, 16)
    }

    func testMemorieIntegrative() {
        let giorni = Dictionary(uniqueKeysWithValues: TerminePredefinito.elenco.map { ($0.id, $0.termine.durata) })
        XCTAssertEqual(giorni["memoria-171ter-1"], 40)
        XCTAssertEqual(giorni["memoria-171ter-2"], 20)
        XCTAssertEqual(giorni["memoria-171ter-3"], 10)
        XCTAssertEqual(giorni["comparsa-risposta"], 70)
    }

    func testDateInvertite() {
        let r = InteressiLegali.calcola(capitale: 1_000, dal: Giorno(2025, 1, 1), al: Giorno(2024, 1, 1))
        XCTAssertTrue(r.periodi.isEmpty)
        XCTAssertEqual(r.totale, 1_000)
    }
}
