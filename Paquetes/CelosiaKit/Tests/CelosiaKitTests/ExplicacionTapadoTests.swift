#if canImport(CoreGraphics)
import CoreGraphics
#endif
import XCTest
@testable import CelosiaKit

final class ExplicacionTests: XCTestCase {
    func testTodosLosItemsTienenLosCuatroTextosEnLosDosIdiomas() throws {
        for item in BCBPCampos.todos.map(\.item) + [0] {
            let ficha = try XCTUnwrap(CatalogoCampos.ficha(item: item), "falta el ítem \(item)")
            for texto in [ficha.nombre, ficha.explicacion, ficha.queHacen, ficha.consejo] {
                XCTAssertFalse(texto.es.isEmpty, "\(item)")
                XCTAssertFalse(texto.en.isEmpty, "\(item)")
                XCTAssertNotEqual(texto.es, texto.en, "\(item) sin traducir")
            }
            XCTAssertEqual(ficha.riesgo, BCBPCampos.definicion(item: item)?.riesgo)
        }
        XCTAssertEqual(CatalogoCampos.fichas.count, BCBPCampos.todos.count + 1)
    }

    func testResumenDeExposicion() throws {
        let minima = ResumenExposicion(try BCBPDecodificador.decodificar(Vectores.a))
        XCTAssertEqual(minima.datos.map(\.tipo), [.reserva, .itinerario])
        XCTAssertEqual(minima.altos, 2)
        let completa = ResumenExposicion(try BCBPDecodificador.decodificar(Vectores.b))
        XCTAssertEqual(completa.datos.map(\.tipo),
                       [.reserva, .billete, .viajeroFrecuente, .itinerario, .equipaje, .usoAerolinea])
        XCTAssertEqual(completa.nivel, .alto)
    }

    func testClasificadorDistingueTarjetaOtraCosaYNada() throws {
        XCTAssertEqual(try ClasificadorLectura.tarjeta(entre: ["https://example.com", Vectores.a]).indice, 1)
        func problema(_ cargas: [String]) -> ProblemaLectura? {
            do { _ = try ClasificadorLectura.tarjeta(entre: cargas); return nil } catch { return error as? ProblemaLectura }
        }
        XCTAssertEqual(problema([]), .sinCodigo)
        XCTAssertEqual(problema([""]), .noEsTarjeta)
        XCTAssertEqual(problema(["https://example.com"]), .noEsTarjeta)
        XCTAssertEqual(problema([String(Vectores.a.prefix(40))]), .codigoDanado(.demasiadoCorto(40)))
        XCTAssertThrowsError(try ClasificadorLectura.tarjeta(texto: " \n")) {
            XCTAssertEqual($0 as? ProblemaLectura, .sinCodigo)
        }
    }

    func testElHistorialNoTieneCamposIdentificativos() throws {
        let documento = try BCBPDecodificador.decodificar(Vectores.b, referencia: dia(2026, 12, 25))
        let registro = try XCTUnwrap(RegistroVuelo.registros(de: documento).first)
        XCTAssertEqual(Set(Mirror(reflecting: registro).children.compactMap(\.label)), RegistroVuelo.propiedadesPermitidas)
        let json = String(decoding: try JSONEncoder().encode(registro), as: UTF8.self)
        for secreto in ["EJEMPLO", "LUIS", "K9QF3M", "2400000017", "00012345678", "0999000123"] {
            XCTAssertFalse(json.contains(secreto), secreto)
        }
        XCTAssertEqual(TotalesHistorial([registro, registro]), TotalesHistorial([registro, registro]))
        XCTAssertEqual(TotalesHistorial([registro]).aeropuertos, 2)
    }
}

final class TapadoTests: XCTestCase {
    private let caja = CGRect(x: 0.1, y: 0.1, width: 0.2, height: 0.05)

    private func linea(_ texto: String) -> TextoReconocido {
        let trozos = texto.split(separator: " ")
        let palabras = trozos.enumerated().map { indice, trozo in
            PalabraReconocida(texto: String(trozo), caja: CGRect(x: 0.1 * Double(indice), y: 0.5, width: 0.09, height: 0.05))
        }
        return TextoReconocido(texto: texto, caja: CGRect(x: 0, y: 0.5, width: 0.1 * Double(trozos.count), height: 0.05), palabras: palabras)
    }

    private func items(_ texto: String, _ vector: String = Vectores.b) throws -> Set<Int> {
        let valores = ValoresSensibles.de(try BCBPDecodificador.decodificar(vector))
        return Set(BuscadorDeValores.buscar(valores, en: linea(texto)).map(\.valor.item))
    }

    func testEncuentraCadaValorSensible() throws {
        XCTAssertEqual(try items("EJEMPLO LUIS MR"), [11])
        XCTAssertEqual(try items("PNR K9QF3M"), [7])
        XCTAssertTrue(try items("999-2400000017").contains(143))
        // También casa con el final de la etiqueta de equipaje (000123): por eso no se exige igualdad.
        XCTAssertTrue(try items("XX 00012345678").contains(236))
        XCTAssertEqual(try items("0999000123"), [23])
        XCTAssertEqual(try items("SEQ 0102"), [107])
    }

    func testToleraConfusionesDelReconocedorYSeparadores() throws {
        XCTAssertEqual(try items("K9OF3M"), [7])
        XCTAssertEqual(try items("K9Q F3M"), [7])
        XCTAssertEqual(try items("ejemplo/luis"), [11])
    }

    func testElTratamientoSeTapaConElNombrePeroNoSuelto() throws {
        let documento = try BCBPDecodificador.decodificar(Vectores.b)
        for texto in ["EJEMPLO LUIS MR", "MR LUIS EJEMPLO"] {
            let zonas = ProponedorZonas.proponer(lecturas: [], textos: [linea(texto)], documento: documento)
            XCTAssertEqual(zonas.count, 1, texto)
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(zonas.first).rect.maxX, 0.29, texto)
        }
        XCTAssertEqual(try items("MR"), [])
    }

    func testNoTapaLoQueNoEsSensible() throws {
        XCTAssertEqual(try items("LPA LHR GATE B22"), [])
        // «ANA» solo cuenta como palabra entera.
        XCTAssertEqual(try items("ANA", Vectores.a), [11])
        XCTAssertEqual(try items("GRAN CANARIA", Vectores.a), [])
    }

    func testLaPropuestaAmpliaElCodigoYNoSeSaleDeLaImagen() throws {
        let lectura = LecturaCodigo(carga: "x", simbologia: .qr, esquinas: [
            CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 0.5), CGPoint(x: 1, y: 1), CGPoint(x: 0.5, y: 1)
        ])
        let zonas = ProponedorZonas.proponer(
            lecturas: [lectura], textos: [linea("EJEMPLO LUIS"), linea("LPA")],
            documento: try BCBPDecodificador.decodificar(Vectores.b)
        )
        XCTAssertEqual(zonas.first?.origen, .codigo)
        XCTAssertEqual(zonas[0].rect.minX, 0.47, accuracy: 1e-9)
        XCTAssertEqual(zonas[0].rect.maxX, 1, accuracy: 1e-9)
        XCTAssertTrue(zonas.dropFirst().allSatisfy { $0.origen == .texto(item: 11) && $0.activa })
        XCTAssertGreaterThan(zonas.count, 1)
    }

    func testElVerificadorNoDaPorBuenoLoQueNoSeComprobo() {
        XCTAssertTrue(ResultadoVerificacion().limpio)
        XCTAssertFalse(ResultadoVerificacion(textoComprobado: false).limpio)
        XCTAssertFalse(ResultadoVerificacion(codigoComprobado: false).limpio)
        XCTAssertFalse(ResultadoVerificacion(metadatos: ["EXIF"]).limpio)
    }

    func testElEvaluadorSenalaCodigosYTextosLegibles() throws {
        let documento = try BCBPDecodificador.decodificar(Vectores.b)
        let codigo = LecturaCodigo(carga: "https://example.com", simbologia: .qr,
                                   esquinas: [caja.origin, CGPoint(x: caja.maxX, y: caja.maxY)])
        let resultado = EvaluadorVerificacion.evaluar(
            lecturas: [codigo], textos: [linea("K9QF3M"), linea("PUERTA")], documento: documento)
        XCTAssertTrue(resultado.quedaCodigo)
        XCTAssertEqual(resultado.textos.map(\.item), [7])
        XCTAssertEqual(resultado.zonasPorTapar.count, 2)
        XCTAssertFalse(resultado.limpio)
    }

    func testLaTramaCruzaLaZonaConElPasoDelDiseno() {
        XCTAssertEqual(Trama.paso(ladoMenorImagen: 700), 12)
        XCTAssertEqual(Trama.paso(ladoMenorImagen: 3000), 50)
        XCTAssertFalse(Trama.cabe(en: CGRect(x: 0, y: 0, width: 500, height: 35), paso: 12))
        let segmentos = Trama.segmentos(en: CGRect(x: 100, y: 50, width: 120, height: 60), paso: 12)
        XCTAssertGreaterThanOrEqual(segmentos.count, 30)
        for s in segmentos { XCTAssertEqual(abs(s.hasta.y - s.desde.y), 120, accuracy: 1e-6) }
        XCTAssertTrue(Trama.segmentos(en: .zero, paso: 12).isEmpty)
    }

    func testRectEnPixelesRedondeaHaciaFuera() {
        let zona = ZonaTapada(rect: CGRect(x: 0.101, y: 0.101, width: 0.1, height: 0.1), origen: .manual)
        XCTAssertEqual(zona.rectEnPixeles(ancho: 100, alto: 100), CGRect(x: 10, y: 10, width: 11, height: 11))
    }

    func testMetadatosJPEGSeDetectanYSeQuitanSinTocarLaImagen() {
        func segmento(_ marca: UInt8, _ cuerpo: [UInt8]) -> [UInt8] {
            [0xFF, marca, UInt8((cuerpo.count + 2) >> 8), UInt8((cuerpo.count + 2) & 0xFF)] + cuerpo
        }
        let jfif = segmento(0xE0, Array("JFIF\0".utf8)), tabla = segmento(0xDB, [1, 2, 3])
        let imagen: [UInt8] = [0xFF, 0xDA, 0, 2, 9, 9, 0xFF, 0xD9]
        let exif = segmento(0xE1, Array("Exif\0\0GPS".utf8)), iptc = segmento(0xED, [1])
        let nota = segmento(0xFE, Array("nota".utf8)), inicio: [UInt8] = [0xFF, 0xD8]
        let partesSucias: [[UInt8]] = [inicio, jfif, exif, iptc, tabla, nota, imagen]
        let partesLimpias: [[UInt8]] = [inicio, jfif, tabla, imagen]
        let sucio = Data(partesSucias.flatMap { $0 })
        XCTAssertEqual(Metadatos.encontrados(en: sucio), ["EXIF", "IPTC", "COM"])
        XCTAssertEqual(Metadatos.limpiar(sucio), Data(partesLimpias.flatMap { $0 }))
    }

    func testMetadatosPNGSeDetectanYSeQuitan() {
        func trozo(_ tipo: String, _ cuerpo: [UInt8]) -> [UInt8] {
            [0, 0, 0, UInt8(cuerpo.count)] + Array(tipo.utf8) + cuerpo + [0, 0, 0, 0]
        }
        let firma: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        let cabecera = trozo("IHDR", [1]), pixeles = trozo("IDAT", [2]), fin = trozo("IEND", [])
        let partesSucias: [[UInt8]] = [firma, cabecera, trozo("eXIf", [7]), trozo("tEXt", [8]), pixeles, fin]
        let partesLimpias: [[UInt8]] = [firma, cabecera, pixeles, fin]
        let sucio = Data(partesSucias.flatMap { $0 })
        XCTAssertEqual(Metadatos.encontrados(en: sucio), ["eXIf", "tEXt"])
        XCTAssertEqual(Metadatos.limpiar(sucio), Data(partesLimpias.flatMap { $0 }))
        XCTAssertEqual(Metadatos.limpiar(Data([1, 2, 3])), Data([1, 2, 3]))
    }
}
