import XCTest
@testable import LexCore

final class GiornoTests: XCTestCase {
    func testGiornoDellaSettimana() {
        XCTAssertEqual(Giorno(2026, 11, 29).nomeGiorno, "domenica")
        XCTAssertEqual(Giorno(2000, 1, 1).nomeGiorno, "sabato")
        XCTAssertEqual(Giorno(2026, 9, 21).nomeGiorno, "lunedì")
    }

    func testAritmetica() {
        XCTAssertEqual(Giorno(2026, 12, 31).aggiungendo(giorni: 1), Giorno(2027, 1, 1))
        XCTAssertEqual(Giorno(2028, 3, 1).aggiungendo(giorni: -1), Giorno(2028, 2, 29))
        XCTAssertEqual(Giorno(2026, 1, 31).aggiungendo(mesi: 1), Giorno(2026, 2, 28))
        XCTAssertEqual(Giorno(2028, 1, 31).aggiungendo(mesi: 1), Giorno(2028, 2, 29))
        XCTAssertEqual(Giorno(2026, 3, 15).aggiungendo(mesi: 6), Giorno(2026, 9, 15))
        XCTAssertEqual(Giorno(2026, 3, 15).aggiungendo(mesi: -3), Giorno(2025, 12, 15))
        XCTAssertEqual(Giorno(2026, 7, 20).giorni(fino: Giorno(2026, 9, 21)), 63)
    }

    func testTestoItaliano() {
        XCTAssertEqual(Giorno(2026, 9, 21).testoEsteso, "lunedì 21 settembre 2026")
        XCTAssertEqual(Giorno(2026, 9, 1).description, "2026-09-01")
    }

    func testConversioneDate() {
        let g = Giorno(2026, 3, 29) // giorno del passaggio all'ora legale
        XCTAssertEqual(Giorno(g.data()), g)
    }
}

final class FestivitaTests: XCTestCase {
    let cal = CalendarioFestivo()

    func testPasqua() {
        XCTAssertEqual(CalendarioFestivo.pasqua(2024), Giorno(2024, 3, 31))
        XCTAssertEqual(CalendarioFestivo.pasqua(2025), Giorno(2025, 4, 20))
        XCTAssertEqual(CalendarioFestivo.pasqua(2026), Giorno(2026, 4, 5))
        XCTAssertTrue(cal.isFestivo(Giorno(2026, 4, 6))) // lunedì dell'Angelo
    }

    func testFesteNazionali() {
        XCTAssertTrue(cal.isFestivo(Giorno(2026, 6, 2)))
        XCTAssertTrue(cal.isFestivo(Giorno(2026, 12, 8)))
        XCTAssertTrue(cal.isFestivo(Giorno(2027, 10, 4)))
        XCTAssertFalse(cal.isFestivo(Giorno(2025, 10, 4)))
        XCTAssertFalse(cal.isFestivo(Giorno(2026, 11, 30)))
    }

    func testSabatoNonUtile() {
        XCTAssertFalse(cal.isFestivo(Giorno(2026, 9, 19)))
        XCTAssertTrue(cal.isNonUtile(Giorno(2026, 9, 19)))
    }

    func testPatrono() {
        let milano = CalendarioFestivo(patrono: Patrono.elenco.first { $0.citta == "Milano" })
        XCTAssertTrue(milano.isFestivo(Giorno(2026, 12, 7)))
        XCTAssertFalse(cal.isFestivo(Giorno(2026, 12, 7)))
    }
}

final class CalcoloTerminiTests: XCTestCase {
    let calc = CalcolatoreTermini()

    func testAppelloConSospensioneESabato() {
        let r = calc.calcola(Termine(durata: 30), da: Giorno(2026, 7, 20))
        XCTAssertEqual(r.scadenzaNaturale, Giorno(2026, 9, 19))
        XCTAssertEqual(r.scadenza, Giorno(2026, 9, 21))
    }

    func testPartenzaInAgosto() {
        let r = calc.calcola(Termine(durata: 30), da: Giorno(2026, 8, 10))
        XCTAssertEqual(r.scadenza, Giorno(2026, 9, 30))
    }

    func testSenzaSospensioneDomenica() {
        let r = calc.calcola(Termine(durata: 15, sospensioneFeriale: false), da: Giorno(2026, 7, 25))
        XCTAssertEqual(r.scadenzaNaturale, Giorno(2026, 8, 9))
        XCTAssertEqual(r.scadenza, Giorno(2026, 8, 10))
    }

    func testNatale() {
        let r = calc.calcola(Termine(durata: 10, sospensioneFeriale: false), da: Giorno(2026, 12, 15))
        XCTAssertEqual(r.scadenzaNaturale, Giorno(2026, 12, 25))
        XCTAssertEqual(r.scadenza, Giorno(2026, 12, 28))
    }

    func testTermineLungoSeiMesi() {
        let r = calc.calcola(Termine(durata: 6, unita: .mesi), da: Giorno(2026, 3, 15))
        XCTAssertEqual(r.scadenza, Giorno(2026, 10, 16))
    }

    func testMesiSenzaAgosto() {
        let r = calc.calcola(Termine(durata: 6, unita: .mesi), da: Giorno(2026, 9, 15))
        XCTAssertEqual(r.scadenza, Giorno(2027, 3, 15))
    }

    func testARitroso() {
        let r = calc.calcola(Termine(durata: 70, direzione: .aRitroso), da: Giorno(2026, 3, 20))
        XCTAssertEqual(r.scadenza, Giorno(2026, 1, 9))
    }

    func testARitrosoConAgosto() {
        let r = calc.calcola(Termine(durata: 40, direzione: .aRitroso), da: Giorno(2026, 9, 30))
        XCTAssertEqual(r.scadenza, Giorno(2026, 7, 21))
    }

    func testARitrosoDomenicaSiAnticipa() {
        let r = calc.calcola(Termine(durata: 10, direzione: .aRitroso), da: Giorno(2026, 11, 25))
        XCTAssertEqual(r.scadenzaNaturale, Giorno(2026, 11, 15))
        XCTAssertEqual(r.scadenza, Giorno(2026, 11, 13))
        XCTAssertFalse(r.avvertenze.isEmpty)
    }

    func testPassaggiSpiegati() {
        let r = calc.calcola(Termine(durata: 30), da: Giorno(2026, 7, 20))
        XCTAssertTrue(r.passaggi.contains { $0.contains("sospensione feriale") })
        XCTAssertTrue(r.passaggi.contains { $0.contains("sabato") })
        XCTAssertEqual(r.passaggi.last, "Ultimo giorno utile: lunedì 21 settembre 2026.")
    }

    func testPredefinitiCalcolabili() {
        for p in TerminePredefinito.elenco {
            _ = calc.calcola(p.termine, da: Giorno(2026, 7, 20))
        }
        XCTAssertEqual(Set(TerminePredefinito.elenco.map(\.id)).count, TerminePredefinito.elenco.count)
    }
}

final class NormattivaTests: XCTestCase {
    func testArticoloCodiceCivile() {
        let r = Normattiva.interpreta("art. 2059 c.c.")
        XCTAssertEqual(r?.url.absoluteString,
                       "https://www.normattiva.it/uri-res/N2Ls?urn:nir:stato:regio.decreto:1942-03-16;262:2~art2059")
    }

    func testVariantiDiScrittura() {
        XCTAssertEqual(Normattiva.interpreta("2043 cc")?.url.absoluteString.hasSuffix(";262:2~art2043"), true)
        XCTAssertEqual(Normattiva.interpreta("art. 360-bis cpc")?.url.absoluteString.hasSuffix(";1443:1~art360bis"), true)
        XCTAssertEqual(Normattiva.interpreta("Art. 32 Cost.")?.url.absoluteString.hasSuffix("1947-12-27~art32"), true)
        XCTAssertEqual(Normattiva.interpreta("articolo 155 del codice di procedura civile")?.url.absoluteString.hasSuffix("~art155"), true)
        XCTAssertNil(Normattiva.interpreta("ciao"))
    }

    func testAtto() {
        let r = Normattiva.atto(.legge, numero: "69", data: Giorno(2009, 6, 18), articolo: "54")
        XCTAssertEqual(r.url.absoluteString,
                       "https://www.normattiva.it/uri-res/N2Ls?urn:nir:stato:legge:2009-06-18;69~art54")
    }
}
