import XCTest
@testable import CelosiaKit

final class DecodificadorTests: XCTestCase {
    private func decodificar(_ texto: String, file: StaticString = #filePath, line: UInt = #line) -> BCBPDocumento? {
        do {
            return try BCBPDecodificador.decodificar(texto)
        } catch {
            XCTFail("No debería fallar: \(error)", file: file, line: line)
            return nil
        }
    }

    private func error(_ texto: String) -> BCBPError? {
        do {
            _ = try BCBPDecodificador.decodificar(texto)
            return nil
        } catch {
            return error as? BCBPError
        }
    }

    private func valor(_ documento: BCBPDocumento, _ item: Int, tramo: Int? = nil) -> String? {
        documento.campo(item, tramo: tramo)?.valorBruto
    }

    // MARK: Vectores

    func testLosVectoresMidenLoQueDiceElPlan() {
        for vector in Vectores.todos {
            XCTAssertEqual(vector.texto.count, vector.longitud, vector.nombre)
        }
    }

    func testTodosLosVectoresSeDecodificanSinAvisos() {
        for vector in Vectores.todos {
            guard let documento = decodificar(vector.texto) else { continue }
            XCTAssertEqual(documento.avisos, [], vector.nombre)
            XCTAssertEqual(documento.campos.count, vector.campos, vector.nombre)
            XCTAssertEqual(documento.textoBruto, vector.texto, vector.nombre)
        }
    }

    func testLosCamposCubrenElTextoEnteroSinHuecosNiSolapes() {
        for vector in Vectores.todos {
            guard let documento = decodificar(vector.texto) else { continue }
            var posicion = 0
            let escalares = Array(vector.texto.unicodeScalars)
            for campo in documento.campos {
                XCTAssertEqual(campo.rango.lowerBound, posicion, "\(vector.nombre), ítem \(campo.item)")
                XCTAssertEqual(
                    campo.valorBruto,
                    String(String.UnicodeScalarView(escalares[campo.rango])),
                    "\(vector.nombre), ítem \(campo.item)"
                )
                posicion = campo.rango.upperBound
            }
            XCTAssertEqual(posicion, vector.longitud, vector.nombre)
        }
    }

    func testIATA1() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.iata1))
        XCTAssertEqual(documento.nombre, "LEOPOLD/EMR")
        XCTAssertEqual(documento.apellido, "LEOPOLD")
        XCTAssertEqual(documento.nombrePila, "EMR")
        XCTAssertEqual(documento.billeteElectronico, "E")
        XCTAssertNil(documento.version)
        XCTAssertNil(documento.seguridad)
        XCTAssertEqual(documento.tramos.count, 1)
        let tramo = documento.tramos[0]
        XCTAssertEqual(tramo.indice, 1)
        XCTAssertEqual(tramo.localizador, "ZQ7O92")
        XCTAssertEqual(tramo.origen, "GVA")
        XCTAssertEqual(tramo.destino, "LHR")
        XCTAssertEqual(tramo.operadora, "BA")
        XCTAssertEqual(tramo.vuelo, "00723")
        XCTAssertEqual(tramo.diaJuliano, 319)
        XCTAssertNil(tramo.fechaDeducida)
        XCTAssertEqual(tramo.cabina, "C")
        XCTAssertEqual(tramo.asiento, "002F")
        XCTAssertEqual(tramo.secuencia, "00009")
        XCTAssertEqual(tramo.estado, "1")
        XCTAssertNil(tramo.viajeroFrecuente)
        XCTAssertNil(tramo.usoAerolinea)
    }

    func testIATA2Tamanos() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.iata2))
        XCTAssertEqual(valor(documento, 6, tramo: 1), "4D")
        XCTAssertEqual(valor(documento, 10), "18")
        XCTAssertEqual(valor(documento, 17, tramo: 1), "2A")
        XCTAssertEqual(valor(documento, 6, tramo: 2), "2E")
        XCTAssertEqual(valor(documento, 17, tramo: 2), "2A")
        XCTAssertEqual(documento.campo(6, tramo: 1)?.rango, 58..<60)
        XCTAssertEqual(documento.campo(6, tramo: 2)?.rango, 172..<174)
    }

    func testIATA2CondicionalesUnicos() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.iata2))
        XCTAssertEqual(documento.version, 6)
        XCTAssertEqual(valor(documento, 8), ">")
        XCTAssertEqual(valor(documento, 15), "1")
        XCTAssertEqual(valor(documento, 12), "W")
        XCTAssertEqual(valor(documento, 14), "W")
        XCTAssertEqual(valor(documento, 22), "6225")
        XCTAssertEqual(valor(documento, 16), "B")
        XCTAssertEqual(documento.campo(21)?.valorLimpio, "AC")
        XCTAssertEqual(valor(documento, 23), "0014123456003")
        XCTAssertEqual(documento.campo(23)?.rango, 75..<88)
        XCTAssertNil(documento.campo(31))
        XCTAssertNil(documento.campo(32))
    }

    func testIATA2Tramos() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.iata2))
        XCTAssertEqual(documento.apellido, "DESMARAIS")
        XCTAssertEqual(documento.nombrePila, "LUC")
        XCTAssertEqual(documento.tramos.count, 2)

        let uno = documento.tramos[0]
        XCTAssertEqual(uno.localizador, "ABC123")
        XCTAssertEqual(uno.origen, "YUL")
        XCTAssertEqual(uno.destino, "FRA")
        XCTAssertEqual(uno.operadora, "AC")
        XCTAssertEqual(uno.vuelo, "0834")
        XCTAssertEqual(uno.diaJuliano, 226)
        XCTAssertEqual(uno.cabina, "F")
        XCTAssertEqual(uno.asiento, "001A")
        XCTAssertEqual(uno.secuencia, "0025")
        XCTAssertEqual(uno.codigoNumericoAerolinea, "014")
        XCTAssertEqual(uno.numeroDocumento, "1234567890")
        XCTAssertEqual(uno.comercializadora, "AC")
        XCTAssertEqual(uno.aerolineaViajeroFrecuente, "AC")
        XCTAssertEqual(uno.viajeroFrecuente, "1234567890123")
        XCTAssertEqual(uno.franquicia, "20K")
        XCTAssertEqual(uno.viaRapida, "Y")
        XCTAssertEqual(uno.usoAerolinea, "LX58Z")

        let dos = documento.tramos[1]
        XCTAssertEqual(dos.indice, 2)
        XCTAssertEqual(dos.localizador, "DEF456")
        XCTAssertEqual(dos.origen, "FRA")
        XCTAssertEqual(dos.destino, "GVA")
        XCTAssertEqual(dos.operadora, "LH")
        XCTAssertEqual(dos.vuelo, "3664")
        XCTAssertEqual(dos.diaJuliano, 227)
        XCTAssertEqual(dos.cabina, "C")
        XCTAssertEqual(dos.asiento, "012C")
        XCTAssertEqual(dos.numeroDocumento, "0987654321")
        XCTAssertEqual(dos.franquicia, "2PC")
        XCTAssertEqual(dos.viaRapida, "N")
        XCTAssertEqual(dos.usoAerolinea, "WQ")
        XCTAssertEqual(documento.campo(7, tramo: 2)?.rango, 137..<144)
    }

    func testIATA2Seguridad() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.iata2))
        let seguridad = try XCTUnwrap(documento.seguridad)
        XCTAssertEqual(seguridad.tipo, "1")
        XCTAssertEqual(seguridad.longitudDeclarada, 100)
        XCTAssertEqual(seguridad.datos.count, 100)
        XCTAssertTrue(seguridad.datos.hasPrefix("GIWVC5EH7JNT"))
        XCTAssertEqual(documento.campo(30)?.rango, 224..<324)
        XCTAssertEqual(documento.campo(30)?.riesgo, .opaco)
    }

    func testVectorAMinimo() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.a))
        XCTAssertEqual(documento.apellido, "MUESTRA")
        XCTAssertEqual(documento.nombrePila, "ANA")
        let tramo = documento.tramos[0]
        XCTAssertEqual(tramo.localizador, "TRZ7K2")
        XCTAssertEqual(tramo.origen, "MAD")
        XCTAssertEqual(tramo.destino, "LPA")
        XCTAssertEqual(tramo.operadora, "XX")
        XCTAssertEqual(tramo.vuelo, "9041")
        XCTAssertEqual(tramo.diaJuliano, 45)
        XCTAssertEqual(tramo.cabina, "Y")
        XCTAssertEqual(tramo.asiento, "014C")
        XCTAssertEqual(tramo.secuencia, "0027")
        XCTAssertEqual(tramo.estado, "0")
        XCTAssertEqual(valor(documento, 6, tramo: 1), "00")
        XCTAssertNil(documento.campo(8))
    }

    func testVectorBCompleto() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.b))
        XCTAssertEqual(documento.apellido, "EJEMPLO")
        XCTAssertEqual(documento.nombrePila, "LUIS MR")
        XCTAssertEqual(documento.version, 7)
        XCTAssertEqual(valor(documento, 22), "6171")
        XCTAssertEqual(valor(documento, 23), "0999000123002")
        let tramo = documento.tramos[0]
        XCTAssertEqual(tramo.localizador, "K9QF3M")
        XCTAssertEqual(tramo.origen, "LPA")
        XCTAssertEqual(tramo.destino, "LHR")
        XCTAssertEqual(tramo.diaJuliano, 172)
        XCTAssertEqual(tramo.codigoNumericoAerolinea, "999")
        XCTAssertEqual(tramo.numeroDocumento, "2400000017")
        XCTAssertEqual(valor(documento, 18, tramo: 1), "0")
        XCTAssertEqual(valor(documento, 108, tramo: 1), "1")
        XCTAssertEqual(tramo.aerolineaViajeroFrecuente, "XX")
        XCTAssertEqual(tramo.viajeroFrecuente, "XX00012345678")
        XCTAssertEqual(documento.campo(89, tramo: 1)?.estado, .vacio)
        XCTAssertEqual(tramo.franquicia, "1PC")
        XCTAssertEqual(tramo.viaRapida, "N")
        XCTAssertEqual(tramo.usoAerolinea, "TRSLZ")
        XCTAssertEqual(documento.campo(4, tramo: 1)?.rango, 132..<137)
        XCTAssertNil(documento.seguridad)
    }

    func testVectorCDosTramosSinMaletas() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.c))
        XCTAssertEqual(documento.version, 6)
        XCTAssertEqual(valor(documento, 10), "0B")
        XCTAssertNil(documento.campo(23))
        XCTAssertEqual(documento.tramos.map(\.origen), ["BCN", "FRA"])
        XCTAssertEqual(documento.tramos.map(\.destino), ["FRA", "NRT"])
        XCTAssertEqual(documento.tramos.map(\.operadora), ["XX", "YY"])
        XCTAssertEqual(documento.tramos.map(\.localizador), ["Q4ZT8P", "Q4ZT8P"])
        XCTAssertEqual(documento.tramos.map(\.diaJuliano), [300, 301])
        XCTAssertEqual(documento.tramos.map(\.viajeroFrecuente), ["YY555000111", "YY555000111"])
        XCTAssertEqual(documento.tramos.map(\.comercializadora), ["XX", "YY"])
        XCTAssertEqual(documento.tramos.map(\.viaRapida), ["Y", "Y"])
        XCTAssertEqual(documento.tramos.map(\.usoAerolinea), [nil, nil])
        XCTAssertEqual(valor(documento, 6, tramo: 2), "2C")
    }

    func testVectorDSeguridadYVersion8() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.d))
        XCTAssertEqual(documento.version, 8)
        let tramo = documento.tramos[0]
        XCTAssertNil(tramo.aerolineaViajeroFrecuente)
        XCTAssertNil(tramo.viajeroFrecuente)
        XCTAssertEqual(documento.campo(236, tramo: 1)?.estado, .vacio)
        XCTAssertEqual(tramo.franquicia, "0PC")
        XCTAssertEqual(documento.seguridad, BCBPSeguridad(tipo: "1", longitudDeclarada: 16, datos: "TRASLUZFIRMAFAKE"))
    }

    func testVectorEBebeSinAsientoNiSecuencia() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.e))
        let tramo = documento.tramos[0]
        XCTAssertEqual(tramo.asiento, "INF")
        XCTAssertNil(tramo.secuencia)
        XCTAssertEqual(documento.campo(107, tramo: 1)?.estado, .vacio)
        XCTAssertEqual(documento.campo(107, tramo: 1)?.valorBruto, "     ")
    }

    // MARK: Riesgo y sección

    func testRiesgoYSeccionDeLosCamposClave() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.b))
        XCTAssertEqual(documento.campo(11)?.riesgo, .alto)
        XCTAssertEqual(documento.campo(11)?.seccion, .identidad)
        XCTAssertEqual(documento.campo(7, tramo: 1)?.riesgo, .alto)
        XCTAssertEqual(documento.campo(7, tramo: 1)?.seccion, .reserva)
        XCTAssertEqual(documento.campo(236, tramo: 1)?.riesgo, .alto)
        XCTAssertEqual(documento.campo(143, tramo: 1)?.riesgo, .alto)
        XCTAssertEqual(documento.campo(26, tramo: 1)?.riesgo, .medio)
        XCTAssertEqual(documento.campo(23)?.seccion, .equipaje)
        XCTAssertEqual(documento.campo(104, tramo: 1)?.riesgo, .bajo)
        XCTAssertEqual(documento.campo(6, tramo: 1)?.riesgo, .tecnico)
        XCTAssertEqual(documento.campo(4, tramo: 1)?.riesgo, .opaco)
    }

    func testLaTablaDeCamposNoRepiteItemsYSusTamanosSuman() {
        let items = BCBPCampos.todos.map(\.item)
        XCTAssertEqual(Set(items).count, items.count)
        XCTAssertEqual(BCBPCampos.cabecera.compactMap(\.tamano).reduce(0, +), BCBPCampos.longitudCabecera)
        XCTAssertEqual(
            BCBPCampos.obligatorios.compactMap(\.tamano).reduce(0, +) + 2,
            BCBPCampos.longitudObligatoriosTramo
        )
        XCTAssertEqual(BCBPCampos.repetidos.compactMap(\.tamano).reduce(0, +), 0x2A)
        XCTAssertEqual(BCBPCampos.unicos.prefix(7).compactMap(\.tamano).reduce(0, +), 0x18)
        XCTAssertEqual(BCBPCampos.definicion(item: 236)?.tamano, 16)
        XCTAssertNil(BCBPCampos.definicion(item: 999))
    }

    // MARK: Errores

    func testErrorVacio() {
        XCTAssertEqual(error(""), .vacio)
        XCTAssertEqual(error("   \n"), .vacio)
    }

    func testErrorFormatoNoM() {
        XCTAssertEqual(error("https://example.com/algo"), .formatoNoM("h"))
        XCTAssertEqual(error("S" + String(Vectores.a.dropFirst())), .formatoNoM("S"))
    }

    func testErrorDemasiadoCorto() {
        XCTAssertEqual(error("M1MUESTRA/ANA"), .demasiadoCorto(13))
        XCTAssertEqual(error(String(Vectores.a.dropLast())), .demasiadoCorto(59))
        // Dice dos tramos pero solo trae uno.
        XCTAssertEqual(error("M2" + String(Vectores.a.dropFirst(2))), .demasiadoCorto(60))
    }

    func testErrorTramosInvalidos() {
        for numero in ["0", "5", "9", "X", " "] {
            XCTAssertEqual(error("M" + numero + String(Vectores.a.dropFirst(2))), .tramosInvalidos, numero)
        }
    }

    func testErrorTamanoNoHexadecimal() {
        XCTAssertEqual(error(String(Vectores.a.dropLast(2)) + "0G"), .tamanoNoHexadecimal(posicion: 58))
        XCTAssertEqual(error(String(Vectores.a.dropLast(2)) + "+1"), .tamanoNoHexadecimal(posicion: 58))
    }

    func testErrorTamanoExcedeTexto() {
        XCTAssertEqual(error(String(Vectores.a.dropLast(2)) + "05"), .tamanoExcedeTexto(posicion: 58))
        XCTAssertEqual(error(String(Vectores.b.dropLast())), .tamanoExcedeTexto(posicion: 58))
    }

    // MARK: Casos raros

    func testLosSaltosDeLineaFinalesNoCuentan() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.a + "\r\n"))
        XCTAssertEqual(documento.textoBruto, Vectores.a)
        XCTAssertEqual(documento.avisos, [])
    }

    func testBloqueRepetidoTruncadoEntregaCampoParcial() throws {
        // Bloque variable de 11: «>6», ítem 10 = 00, ítem 17 = 05 y cinco caracteres (142 entero y 143 a medias).
        let texto = String(Vectores.a.dropLast(2)) + "0B>6000599924"
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertEqual(documento.version, 6)
        XCTAssertEqual(documento.tramos[0].codigoNumericoAerolinea, "999")
        XCTAssertEqual(documento.campo(143, tramo: 1)?.estado, .parcial)
        XCTAssertEqual(documento.campo(143, tramo: 1)?.valorBruto, "24")
        XCTAssertNil(documento.campo(18, tramo: 1))
        XCTAssertEqual(documento.avisos, [.campoParcial(item: 143, tramo: 1)])
    }

    func testTamanoInteriorQueNoCabeSeRecortaConAviso() throws {
        // El ítem 17 dice 2A (42) pero el bloque del ítem 6 solo deja 3 caracteres.
        let texto = String(Vectores.a.dropLast(2)) + "09>6002A999"
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertEqual(documento.tramos[0].codigoNumericoAerolinea, "999")
        XCTAssertNil(documento.campo(143, tramo: 1))
        XCTAssertEqual(documento.avisos, [.tamanoIncoherente(item: 17, posicion: 64)])
    }

    func testBloqueSinMarcaDeVersionSeEntregaComoUsoDeAerolinea() throws {
        let texto = String(Vectores.a.dropLast(2)) + "04ABCD"
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertNil(documento.version)
        XCTAssertEqual(documento.tramos[0].usoAerolinea, "ABCD")
        XCTAssertEqual(documento.avisos, [.sinMarcaDeVersion(posicion: 60)])
    }

    func testVersionDesconocidaSeDecodificaPorTamanos() throws {
        let texto = Vectores.b.replacingOccurrences(of: ">718", with: ">918")
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertEqual(documento.version, 9)
        XCTAssertEqual(documento.tramos[0].viajeroFrecuente, "XX00012345678")
        XCTAssertEqual(documento.avisos, [])
    }

    func testBloqueUnicoConUnCampoAMediasLoEntregaParcial() throws {
        // Ítem 10 = 1A: los 24 caracteres habituales y dos más, que son el principio del ítem 31.
        let texto = Vectores.b
            .replacingOccurrences(of: "04D>718", with: "04F>71A")
            .replacingOccurrences(of: "30022A9", with: "3002ZZ2A9")
        XCTAssertEqual(texto.count, 139)
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertEqual(documento.avisos, [.campoParcial(item: 31, tramo: nil)])
        XCTAssertEqual(documento.campo(31)?.estado, .parcial)
        XCTAssertEqual(documento.campo(31)?.valorBruto, "ZZ")
        XCTAssertEqual(documento.tramos[0].numeroDocumento, "2400000017")
        XCTAssertEqual(documento.tramos[0].usoAerolinea, "TRSLZ")
    }

    func testCamposDeUnaVersionFuturaDanAvisoYNoDescolocanElResto() throws {
        // Ítem 17 = 2C: los 42 caracteres conocidos más dos que no sabemos interpretar.
        let texto = Vectores.b
            .replacingOccurrences(of: "04D>718", with: "04F>718")
            .replacingOccurrences(of: "22A9992", with: "22C9992")
            .replacingOccurrences(of: "1PCNTRSLZ", with: "1PCNZZTRSLZ")
        XCTAssertEqual(texto.count, 139)
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertEqual(documento.avisos, [.datosDesconocidos(rango: 132..<134)])
        XCTAssertEqual(documento.tramos[0].viaRapida, "N")
        XCTAssertEqual(documento.tramos[0].usoAerolinea, "TRSLZ")
        XCTAssertEqual(documento.campo(4, tramo: 1)?.rango, 134..<139)
    }

    func testMinusculasDanAvisoPeroSeDecodifica() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.a.lowercased()))
        XCTAssertEqual(documento.avisos, [.minusculas])
        XCTAssertEqual(documento.tramos[0].origen, "mad")
    }

    func testCaracteresNoASCIIDanAvisoConSuPosicion() throws {
        let texto = Vectores.a.replacingOccurrences(of: "MUESTRA/ANA", with: "MUESTRA/AÑA")
        XCTAssertEqual(texto.unicodeScalars.count, 60)
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertEqual(documento.avisos, [.caracteresNoASCII(posiciones: [11])])
        XCTAssertEqual(documento.nombrePila, "AÑA")
        XCTAssertEqual(documento.tramos[0].destino, "LPA")
    }

    func testDiaJulianoInvalidoDaAviso() throws {
        let texto = Vectores.a.replacingOccurrences(of: " 045Y", with: " 400Y")
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertNil(documento.tramos[0].diaJuliano)
        XCTAssertEqual(documento.avisos, [.diaJulianoInvalido(tramo: 1)])
    }

    func testSeguridadMasCortaDeLoDeclaradoDaAviso() throws {
        let texto = String(Vectores.d.dropLast(4))
        let documento = try XCTUnwrap(decodificar(texto))
        XCTAssertEqual(documento.seguridad?.datos, "TRASLUZFIRMA")
        XCTAssertEqual(documento.seguridad?.longitudDeclarada, 16)
        XCTAssertEqual(documento.avisos, [.seguridadIncompleta(declarado: 16, real: 12)])
    }

    func testTextoDespuesDelFinalDaAviso() throws {
        let documento = try XCTUnwrap(decodificar(Vectores.a + "BASURA"))
        XCTAssertEqual(documento.avisos, [.datosSobrantes(rango: 60..<66)])
        XCTAssertEqual(documento.tramos[0].destino, "LPA")
    }

    func testTresYCuatroTramos() throws {
        let tramo = String(Vectores.a.dropFirst(23))
        XCTAssertEqual(tramo.count, 37)
        for numero in [3, 4] {
            let cabecera = "M\(numero)" + String(Vectores.a.dropFirst(2).prefix(21))
            let texto = cabecera + String(repeating: tramo, count: numero)
            XCTAssertEqual(texto.count, 23 + 37 * numero)
            let documento = try XCTUnwrap(decodificar(texto))
            XCTAssertEqual(documento.tramos.count, numero)
            XCTAssertEqual(documento.tramos.map(\.indice), Array(1...numero))
            XCTAssertEqual(documento.tramos.last?.destino, "LPA")
            XCTAssertEqual(documento.campo(7, tramo: numero)?.rango.lowerBound, 23 + 37 * (numero - 1))
            XCTAssertEqual(documento.avisos, [])
        }
    }

    // MARK: Robustez

    /// Generador con semilla fija (SplitMix64) para que la prueba sea reproducible.
    private struct Azar: RandomNumberGenerator {
        var estado: UInt64
        mutating func next() -> UInt64 {
            estado &+= 0x9E37_79B9_7F4A_7C15
            var z = estado
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    func testMilCadenasAleatoriasNoRompenElDecodificador() {
        var azar = Azar(estado: 20261224)
        let alfabeto = Array("M1234 >^/0123456789ABCDEFXYZabcñ€\n")
        var decodificadas = 0
        for _ in 0..<1000 {
            let longitud = Int.random(in: 0...400, using: &azar)
            var texto = String((0..<longitud).map { _ in alfabeto.randomElement(using: &azar)! })
            // La mitad empieza como una tarjeta de verdad, para llegar más lejos en el decodificador.
            if Bool.random(using: &azar) {
                texto = "M" + String(Int.random(in: 1...4, using: &azar)) + texto
            }
            if let documento = try? BCBPDecodificador.decodificar(texto) {
                decodificadas += 1
                XCTAssertFalse(documento.tramos.isEmpty)
                XCTAssertTrue(documento.campos.allSatisfy { $0.rango.upperBound <= texto.unicodeScalars.count })
            }
        }
        XCTAssertGreaterThan(decodificadas, 0)
    }

    func testVectoresMutadosNuncaLanzanOtraCosaQueBCBPError() {
        var azar = Azar(estado: 792)
        let sustitutos = Array("0123456789ABCDEF >^ZÑ")
        for vector in Vectores.todos {
            let original = Array(vector.texto)
            for _ in 0..<300 {
                var mutado = original
                for _ in 0..<Int.random(in: 1...3, using: &azar) {
                    mutado[Int.random(in: 0..<mutado.count, using: &azar)] = sustitutos.randomElement(using: &azar)!
                }
                if Bool.random(using: &azar) {
                    mutado.removeLast(Int.random(in: 0..<min(20, mutado.count), using: &azar))
                }
                do {
                    _ = try BCBPDecodificador.decodificar(String(mutado))
                } catch {
                    XCTAssertTrue(error is BCBPError, "\(error)")
                }
            }
        }
    }
}
