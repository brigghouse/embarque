import XCTest
@testable import CelosiaKit

struct AzarFijo: RandomNumberGenerator {
    var estado: UInt64
    mutating func next() -> UInt64 {
        estado &+= 0x9E37_79B9_7F4A_7C15
        var z = estado
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

func dia(_ anio: Int, _ mes: Int, _ dia: Int, hora: Int = 12) -> Date {
    BCBPFechas.calendario.date(from: DateComponents(year: anio, month: mes, day: dia, hour: hora))!
}

final class CodificadorFechasTests: XCTestCase {
    func testCodificarReproduceLosVectoresLiteralmente() throws {
        for vector in Vectores.todos {
            let documento = try BCBPDecodificador.decodificar(vector.texto)
            XCTAssertEqual(BCBPCodificador.codificar(documento), vector.texto, vector.nombre)
        }
    }

    func testIdaYVueltaDeQuinientosDocumentosAleatorios() throws {
        var azar = AzarFijo(estado: 500)
        let letras = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        for numero in 0..<500 {
            var campos: [BCBPCampo] = []
            func anadir(_ d: BCBPDefinicionCampo, _ tramo: Int?, valor: String? = nil, tamano: Int? = nil) {
                let largo = valor?.count ?? tamano ?? d.tamano ?? 0
                guard largo > 0 else { return }
                let vacio = Int.random(in: 0..<5, using: &azar) == 0
                let texto = valor ?? (vacio ? String(repeating: " ", count: largo)
                    : String((0..<largo).map { _ in letras.randomElement(using: &azar)! }))
                campos.append(BCBPCampo(item: d.item, tramo: tramo, rango: 0..<0, valorBruto: texto,
                                        valorLimpio: "", estado: .completo, riesgo: d.riesgo, seccion: d.seccion))
            }
            let tramos = Int.random(in: 1...4, using: &azar)
            for d in BCBPCampos.cabecera {
                anadir(d, nil, valor: d.item == 1 ? "M" : d.item == 5 ? "\(tramos)" : nil)
            }
            for tramo in 1...tramos {
                for d in BCBPCampos.obligatorios { anadir(d, tramo) }
                anadir(BCBPCampos.tamanoBloqueVariable, tramo, valor: "00")
                guard Bool.random(using: &azar) else { continue }
                if tramo == 1 {
                    anadir(BCBPCampos.inicioVersion, nil, valor: ">")
                    anadir(BCBPCampos.numeroVersion, nil, valor: "\(Int.random(in: 1...9, using: &azar))")
                    anadir(BCBPCampos.tamanoBloqueUnico, nil, valor: "00")
                    for d in BCBPCampos.unicos.prefix(Int.random(in: 0...9, using: &azar)) { anadir(d, nil) }
                }
                anadir(BCBPCampos.tamanoBloqueRepetido, tramo, valor: "00")
                for d in BCBPCampos.repetidos.prefix(Int.random(in: 0...10, using: &azar)) { anadir(d, tramo) }
                anadir(BCBPCampos.usoAerolinea, tramo, tamano: Int.random(in: 0...30, using: &azar))
            }
            if Bool.random(using: &azar) {
                anadir(BCBPCampos.inicioSeguridad, nil, valor: "^")
                anadir(BCBPCampos.tipoSeguridad, nil, valor: "1")
                anadir(BCBPCampos.longitudSeguridad, nil, valor: "00")
                anadir(BCBPCampos.datosSeguridad, nil, tamano: Int.random(in: 1...100, using: &azar))
            }
            let texto = BCBPCodificador.codificar(campos: campos)
            let documento = try BCBPDecodificador.decodificar(texto)
            XCTAssertEqual(documento.campos.map(\.item), campos.map(\.item), "documento \(numero)")
            XCTAssertEqual(documento.campos.map(\.tramo), campos.map(\.tramo), "documento \(numero)")
            XCTAssertEqual(BCBPCodificador.codificar(documento), texto)
            XCTAssertEqual(try BCBPDecodificador.decodificar(BCBPCodificador.codificar(documento)), documento)
        }
    }

    func testCamposDeVersionFuturaSeConservanEnElModeloYAlRecodificar() throws {
        let texto = Vectores.b.replacingOccurrences(of: "04D>718", with: "04F>918")
            .replacingOccurrences(of: "22A9992", with: "22C9992")
            .replacingOccurrences(of: "1PCNTRSLZ", with: "1PCNZZTRSLZ")
        let documento = try BCBPDecodificador.decodificar(texto)
        XCTAssertEqual(documento.version, 9)
        XCTAssertEqual(documento.campo(0, tramo: 1)?.valorBruto, "ZZ")
        XCTAssertEqual(documento.campo(0, tramo: 1)?.riesgo, .opaco)
        XCTAssertEqual(BCBPCodificador.codificar(documento), texto)
    }

    func testPrimeroYUltimoDiaDelAnio() {
        XCTAssertEqual(BCBPFechas.fecha(anio: 2027, diaJuliano: 1), dia(2027, 1, 1))
        XCTAssertEqual(BCBPFechas.fecha(anio: 2027, diaJuliano: 365), dia(2027, 12, 31))
    }

    func testDia366SoloEnBisiesto() {
        XCTAssertEqual(BCBPFechas.fecha(anio: 2028, diaJuliano: 366), dia(2028, 12, 31))
        XCTAssertNil(BCBPFechas.fecha(anio: 2027, diaJuliano: 366))
        XCTAssertNil(BCBPFechas.fecha(anio: 2028, diaJuliano: 0))
        XCTAssertNil(BCBPFechas.deducir(diaJuliano: 366, referencia: dia(2026, 6, 1)))
        XCTAssertEqual(BCBPFechas.deducir(diaJuliano: 366, referencia: dia(2029, 1, 5)), dia(2028, 12, 31))
    }

    func testCruceDeAnioEnLosDosSentidos() {
        XCTAssertEqual(BCBPFechas.deducir(diaJuliano: 360, referencia: dia(2027, 1, 5)), dia(2026, 12, 26))
        XCTAssertEqual(BCBPFechas.deducir(diaJuliano: 5, referencia: dia(2026, 12, 25)), dia(2027, 1, 5))
    }

    func testConFechaDeEmisionElAnioNoEsDeducido() throws {
        let documento = try BCBPDecodificador.decodificar(Vectores.iata2, referencia: dia(2017, 3, 1))
        XCTAssertEqual(documento.tramos[0].fechaDeducida, dia(2016, 8, 13))
        XCTAssertFalse(documento.tramos[0].anioDeducido)
        XCTAssertEqual(BCBPFechas.deducir(diaJuliano: 3, emision: dia(2026, 12, 30)), dia(2027, 1, 3))
    }

    func testSinFechaDeEmisionElAnioEsDeducido() throws {
        let documento = try BCBPDecodificador.decodificar(Vectores.a, referencia: dia(2026, 12, 25))
        XCTAssertEqual(documento.tramos[0].fechaDeducida, dia(2027, 2, 14))
        XCTAssertTrue(documento.tramos[0].anioDeducido)
        XCTAssertNil(try BCBPDecodificador.decodificar(Vectores.a).tramos[0].fechaDeducida)
    }

    func testElDigitoDeEmisionEligeLaDecadaMasCercana() {
        XCTAssertEqual(BCBPFechas.anioDeEmision(digito: 6, referencia: dia(2026, 5, 1)), 2026)
        XCTAssertEqual(BCBPFechas.anioDeEmision(digito: 9, referencia: dia(2031, 5, 1)), 2029)
        XCTAssertEqual(BCBPFechas.anioDeEmision(digito: 0, referencia: dia(2029, 12, 31)), 2030)
        XCTAssertNil(BCBPFechas.emision("6A25", referencia: dia(2026, 5, 1)))
    }
}
