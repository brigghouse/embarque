import Foundation
import XCTest
@testable import CelosiaKit

/// Fallos encontrados en la revisión de seguridad, sin Vision (también en Linux).
final class RevisionSeguridadTests: XCTestCase {
    private func linea(_ texto: String, x: CGFloat = 0.1, y: CGFloat = 0.1, alto: CGFloat = 0.03) -> TextoReconocido {
        var cursor = x
        let palabras = texto.split(separator: " ").map { trozo -> PalabraReconocida in
            let ancho = CGFloat(trozo.count) * 0.015
            defer { cursor += ancho + 0.015 }
            return PalabraReconocida(texto: String(trozo), caja: CGRect(x: cursor, y: y, width: ancho, height: alto))
        }
        return TextoReconocido(
            texto: texto, caja: CGRect(x: x, y: y, width: CGFloat(texto.count) * 0.015, height: alto), palabras: palabras)
    }

    private func tarjeta(_ nombre: String, _ localizador: String = "K9QF3M") throws -> BCBPDocumento {
        let campo = String(nombre.padding(toLength: 20, withPad: " ", startingAt: 0))
        return try BCBPDecodificador.decodificar("M1\(campo)E\(localizador) LPALHRXX 9318 172Y023A0102 000")
    }

    private func items(_ lineas: [TextoReconocido], _ documento: BCBPDocumento? = nil) -> [Int] {
        BuscadorDeTextos.buscar(lineas, documento: documento).map(\.item)
    }

    // MARK: Nombres

    func testNombrePegadoEnElCodigoYEnVariasLineasEnElPapel() throws {
        let documento = try tarjeta("LOPEZGARCIA/JUANCARLOSMR")
        for impreso in ["JUAN CARLOS", "Lopez", "García"] {
            XCTAssertTrue(items([linea(impreso)], documento).contains(11), impreso)
        }
    }

    func testTratamientoPegadoAlNombre() throws {
        XCTAssertTrue(items([linea("John")], try tarjeta("SMITH/JOHNMR")).contains(11))
    }

    func testNombreCortadoALosVeinteCaracteres() throws {
        XCTAssertTrue(items([linea("Alejandro")], try tarjeta("FERNANDEZPRIETO/ALEJ")).contains(11))
    }

    func testDieresisYLetrasDeOtrosIdiomas() throws {
        XCTAssertTrue(items([linea("Müller")], try tarjeta("MUELLER/BJOERN")).contains(11))
        XCTAssertTrue(items([linea("Björn")], try tarjeta("MUELLER/BJOERN")).contains(11))
        XCTAssertTrue(items([linea("Łukasz")], try tarjeta("ZELAZNY/LUKASZ")).contains(11))
        XCTAssertTrue(items([linea("Şahin")], try tarjeta("SAHIN/EMRE")).contains(11))
    }

    func testUnFalloDelReconocedorNoEscondeElLocalizador() throws {
        XCTAssertEqual(items([linea("K9QE3M")], try tarjeta("PRUEBA/ANA")), [7])
        XCTAssertEqual(items([linea("WSXHOP")], try tarjeta("PRUEBA/ANA", "W3XH8P")), [7])
    }

    // MARK: Lo impreso que el código no lleva

    func testLocalizadorDeOtraAerolineaPorSuRotulo() throws {
        XCTAssertEqual(items([linea("LOCALIZADOR H7RT2W")]), [7])
        XCTAssertEqual(items([linea("Booking ref: H7RT2W")]).first, 7)
        XCTAssertEqual(items([linea("PNR"), linea("QWERTY", y: 0.14)]), [7])
    }

    func testBilleteViajeroYMaleta() {
        XCTAssertEqual(items([linea("999 2400000017")]), [143])
        XCTAssertEqual(items([linea("9992400000017")]), [143])
        XCTAssertEqual(items([linea("FQTV YY 555 000 111")]), [236])
        XCTAssertEqual(items([linea("FF YY555000111")]), [236])
        XCTAssertTrue(items([linea("BAG TAG 0999 000123")]).contains(23))
    }

    func testOtroPasajero() {
        XCTAssertEqual(items([linea("PEREZ LUCIA MISS")]), [11])
        XCTAssertEqual(items([linea("PASAJERO"), linea("Lucía Pérez", y: 0.14)]), [11])
    }

    /// Con el valor tapado, el rótulo no puede señalar la línea siguiente: la comprobación no pasaría nunca.
    func testElRotuloSoloNoDaFalsosPositivos() {
        XCTAssertEqual(items([linea("PASAJERO"), linea("MADRID", y: 0.19)]), [])
        XCTAssertEqual(items([linea("PASSENGER FLIGHT SEAT")]), [])
        XCTAssertEqual(items([linea("SALIDA/DEPARTURE 10:40 PUERTA/GATE B12")]), [])
        XCTAssertEqual(items([linea("Booking Number Status")]), [])
        XCTAssertEqual(items([linea("Tel. 928 123 456")]), [])
    }

    /// Nombre ya tapado y, debajo, los aeropuertos en letra enorme: no son el nombre.
    func testLosAeropuertosEnGrandeNoSeTomanPorElNombre() {
        XCTAssertEqual(items([linea("Nombre Name", y: 0.1, alto: 0.03), linea("MAD LPA", y: 0.22, alto: 0.14)]), [])
        XCTAssertTrue(items([linea("Nombre Name", y: 0.1, alto: 0.03), linea("PEREZ LUIS", y: 0.14, alto: 0.05)]).contains(11))
    }

    /// «27 OCT» leído al revés es «TOO 15», y la secuencia de la tarjeta es 0015.
    func testLaSecuenciaNoSeBuscaEnEspejo() throws {
        let documento = try BCBPDecodificador.decodificar("M1PRUEBA/MARTA        EQ4ZT8P BCNFRAXX 9120 300J002K0015 000")
        var fecha = linea("TOO 15")
        XCTAssertEqual(items([fecha], documento), [107])
        fecha.giro = .espejo
        XCTAssertEqual(items([fecha], documento), [])
    }

    func testElGiroVaYVuelve() {
        let r = CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.05)
        for giro in GiroTexto.allCases {
            let vuelta = giro.enGirada(giro.enOriginal(r))
            XCTAssertEqual(vuelta.minX, r.minX, accuracy: 1e-9)
            XCTAssertEqual(vuelta.minY, r.minY, accuracy: 1e-9)
            XCTAssertEqual(vuelta.width, r.width, accuracy: 1e-9)
        }
    }

    /// Rótulo y valor en vertical: el valor está al lado en la imagen, pero debajo al leerlo.
    func testRotuloYValorEnVertical() {
        let giro = GiroTexto.haciaAbajo
        let lineas = [linea("PNR"), linea("QWERTY", y: 0.14)].map { l in
            TextoReconocido(texto: l.texto, caja: giro.enOriginal(l.caja),
                            palabras: l.palabras.map { .init(texto: $0.texto, caja: giro.enOriginal($0.caja)) }, giro: giro)
        }
        XCTAssertEqual(items(lineas), [7])
    }

    func testLetraPequena() {
        // `linea` da 0,015 de ancho por letra: 9 px en una imagen de 600 y 45 en una de 3000.
        let lineas = ["PASSENGER", "MULLER", "SEAT", "23A"].map { linea($0) }
        XCTAssertTrue(lineas.letraPequena(en: CGSize(width: 600, height: 800)))
        XCTAssertFalse(lineas.letraPequena(en: CGSize(width: 3000, height: 4000)))
        XCTAssertFalse([TextoReconocido]().letraPequena(en: CGSize(width: 600, height: 800)))
    }

    // MARK: Decodificador hostil

    func testEntradasHostilesNuncaRompen() {
        var generador = SystemRandomNumberGenerator()
        let base = Array("M1EJEMPLO/LUIS MR     EK9QF3M LPALHRXX 9318 172Y023A0102 04D>7180WM6171BXX 09990001230022A999240000001701XX XX XX00012345678    1PCNTRSLZ^1FFABC".unicodeScalars)
        let raros: [Unicode.Scalar] = ["F", "f", "0", "9", ">", "^", " ", "\u{0}", "\u{301}", "ñ", "\u{1F600}", "\n", "\u{FFFD}", "٣"]
        for vuelta in 0..<20_000 {
            var texto = base
            for _ in 0..<Int.random(in: 1...6, using: &generador) {
                texto[Int.random(in: 0..<texto.count, using: &generador)] = raros.randomElement(using: &generador)!
            }
            if vuelta % 3 == 0 { texto.removeLast(Int.random(in: 0..<texto.count, using: &generador)) }
            let cadena = String(String.UnicodeScalarView(texto))
            guard let documento = try? BCBPDecodificador.decodificar(cadena, referencia: Date()) else { continue }
            let total = documento.textoBruto.unicodeScalars.count
            XCTAssertTrue(documento.campos.allSatisfy { $0.rango.upperBound <= total })
            _ = ValoresSensibles.de(documento)
            _ = ResumenExposicion(documento)
        }
    }

    func testUnTextoEnormeSeRechazaSinLeerlo() {
        let enorme = "M1" + String(repeating: "A", count: 5_000_000)
        XCTAssertThrowsError(try BCBPDecodificador.decodificar(enorme)) { XCTAssertEqual($0 as? BCBPError, .demasiadoLargo) }
    }
}
