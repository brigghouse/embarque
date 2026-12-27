import CelosiaKit
import CoreGraphics
import CoreImage
import XCTest
@testable import Celosia

/// Vision, tapado, exportación y verificación sobre las muestras (T3 y T9 del plan), en el simulador.
final class NucleoVisionTests: XCTestCase {
    private struct Manifiesto: Decodable { let muestras: [String: Muestra] }
    private struct Muestra: Decodable {
        struct Caja: Decodable {
            let x, y, ancho, alto: Double
            var rect: CGRect { CGRect(x: x, y: y, width: ancho, height: alto) }
        }
        struct Texto: Decodable { let item: Int; let texto: String; let caja: Caja }
        let cadena: String?
        let cajaCodigo: Caja?
        let textoSensible: [Texto]?
    }

    private static let tarjetas = ["tarjeta-A.png", "tarjeta-B.png", "tarjeta-C.png", "tarjeta-D.png"]

    private func datos(_ archivo: String) throws -> Data {
        try Data(contentsOf: try XCTUnwrap(Bundle.main.url(forResource: archivo, withExtension: nil), archivo))
    }

    private func imagen(_ archivo: String) throws -> ImagenTarjeta { try ImagenTarjeta(datos: datos(archivo)) }

    private func muestra(_ archivo: String) throws -> Muestra {
        let manifiesto = try JSONDecoder().decode(Manifiesto.self, from: datos("muestras.json"))
        return try XCTUnwrap(manifiesto.muestras[archivo])
    }

    // MARK: T3, humo de Vision

    private func comprobarLectura(_ archivo: String, _ simbologia: Simbologia) throws {
        let resultado = LectorCodigos().leerConDetalle(try imagen(archivo))
        print("VISION \(archivo): \(resultado.estrategia), ejecutado \(resultado.ejecutado)")
        XCTAssertEqual(resultado.lecturas.map(\.carga), [try XCTUnwrap(muestra(archivo).cadena)])
        XCTAssertEqual(resultado.lecturas.first?.simbologia, simbologia)
    }

    func testLeePDF417() throws { try comprobarLectura("codigo-A-pdf417.png", .pdf417) }
    func testLeeAztec() throws { try comprobarLectura("codigo-B-aztec.png", .aztec) }
    func testLeeQR() throws { try comprobarLectura("codigo-C-qr.png", .qr) }
    func testLeeDataMatrix() throws { try comprobarLectura("codigo-D-datamatrix.png", .dataMatrix) }

    func testSinCodigoDevuelveVacioYElQRDeUnaWebNoEsTarjeta() throws {
        let vacia = LectorCodigos().leerConDetalle(try imagen("sin-codigo.png"))
        XCTAssertTrue(vacia.ejecutado)
        XCTAssertEqual(vacia.lecturas, [])
        XCTAssertEqual(Analizador.analizar(try imagen("sin-codigo.png")).problema, .sinCodigo)
        XCTAssertEqual(Analizador.analizar(try imagen("qr-web.png")).problema, .noEsTarjeta)
    }

    // MARK: Fotogramas de la cámara

    /// Escenas de una cámara vertical a 1080 x 1920, con lo que debe leerse en cada una.
    func testLeeLosFotogramasDeLaCamara() throws {
        let carpeta = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "escenas", withExtension: nil))
        let esperado = try XCTUnwrap(JSONSerialization.jsonObject(
            with: Data(contentsOf: carpeta.appendingPathComponent("esperado.json"))) as? [String: Any])
        XCTAssertEqual(esperado.count, 8)
        let contexto = LecturaFotograma.contexto()
        for (nombre, texto) in esperado.sorted(by: { $0.key < $1.key }) {
            let foto = try ImagenTarjeta(datos: Data(contentsOf: carpeta.appendingPathComponent(nombre + ".jpg")))
            let fotograma = try XCTUnwrap(LecturaFotograma.imagen(try buffer(foto), contexto: contexto))
            XCTAssertEqual(fotograma.tamano, foto.tamano)
            let lectura = LecturaFotograma.leer(fotograma, contexto: contexto)
            print("VISION escena \(nombre): \(lectura?.codigo.simbologia.rawValue ?? "nada")")
            XCTAssertEqual(lectura?.codigo.carga, texto as? String, nombre)
            // La imagen que se entrega tiene que poder leerse otra vez, o no habrá nada que tapar.
            if let lectura {
                XCTAssertEqual(lectura.imagen.tamano, foto.tamano)
                XCTAssertEqual(LectorCodigos.leerFotograma(lectura.imagen)?.carga, lectura.codigo.carga, nombre)
            }
        }
    }

    private func buffer(_ imagen: ImagenTarjeta) throws -> CVPixelBuffer {
        var salida: CVPixelBuffer?
        CVPixelBufferCreate(nil, imagen.ancho, imagen.alto, kCVPixelFormatType_32BGRA,
                            [kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary, &salida)
        let buffer = try XCTUnwrap(salida)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let contexto = try XCTUnwrap(CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: imagen.ancho, height: imagen.alto, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue))
        contexto.draw(imagen.cgImage, in: CGRect(origin: .zero, size: imagen.tamano))
        return buffer
    }

    // MARK: Importar

    func testElPDFSeAbreYSeDecodifica() async throws {
        let analisis = try await Analizador.analizar(datos: datos("tarjeta-A.pdf"))
        XCTAssertEqual(analisis.documento?.textoBruto, try muestra("tarjeta-A.pdf").cadena)
    }

    func testUnArchivoQueNoEsImagenDaErrorPropio() {
        XCTAssertThrowsError(try ImagenTarjeta(datos: Data("hola".utf8))) {
            XCTAssertEqual($0 as? ErrorImportacion, .ilegible)
        }
        XCTAssertThrowsError(try ImagenTarjeta(datos: Data("%PDF-1.7 roto".utf8))) {
            XCTAssertEqual($0 as? ErrorImportacion, .ilegible)
        }
    }

    // MARK: T9, tapado y verificación

    /// Independiente del reconocimiento: la zona del código cubre la caja conocida.
    func testLaPropuestaCubreElCodigoDeLasCuatroTarjetas() throws {
        for archivo in Self.tarjetas {
            let analisis = Analizador.analizar(try imagen(archivo))
            XCTAssertFalse(analisis.letraPequena, archivo)
            let caja = try XCTUnwrap(muestra(archivo).cajaCodigo).rect
            let zona = try XCTUnwrap(analisis.zonas.first { $0.origen == .codigo }, archivo).rect
            // La caja del manifiesto incluye el margen blanco: basta con cubrir su centro casi entero.
            let nucleo = caja.insetBy(dx: caja.width * 0.12, dy: caja.height * 0.12)
            XCTAssertTrue(zona.contains(nucleo), "\(archivo): \(zona) no cubre \(nucleo)")
        }
    }

    func testLaPropuestaCubreElNoventaPorCientoDelTextoSensible() throws {
        for archivo in Self.tarjetas {
            let analisis = Analizador.analizar(try imagen(archivo))
            try XCTSkipIf(analisis.textos.isEmpty, "El simulador no reconoce texto")
            let sensibles = try XCTUnwrap(muestra(archivo).textoSensible)
            let fuera = sensibles.filter { texto in
                let caja = texto.caja.rect
                return !analisis.zonas.contains {
                    let corte = $0.rect.intersection(caja)
                    return !corte.isNull && corte.width * corte.height >= 0.9 * caja.width * caja.height
                }
            }
            XCTAssertLessThanOrEqual(Double(fuera.count), 0.1 * Double(sensibles.count),
                                     "\(archivo) sin cubrir: \(fuera.map(\.texto)); leído: \(analisis.textos.map(\.texto))")
        }
    }

    func testTrasTaparElVerificadorQuedaLimpioEnLosDosFormatos() throws {
        for archivo in Self.tarjetas {
            let analisis = Analizador.analizar(try imagen(archivo))
            for formato in [FormatoExportacion.jpeg(calidad: 0.92), .png] {
                let publicacion = try Publicador.publicarAhora(
                    analisis.imagen, zonas: analisis.zonas, documento: analisis.documento, formato: formato)
                let verificacion = publicacion.verificacion
                XCTAssertTrue(verificacion.codigoComprobado)
                XCTAssertEqual(verificacion.codigos, [], "\(archivo) \(formato)")
                XCTAssertEqual(verificacion.textos, [], "\(archivo) \(formato)")
                XCTAssertEqual(verificacion.metadatos, [])
                XCTAssertEqual(publicacion.imagen.ancho, analisis.imagen.ancho)
                XCTAssertEqual(publicacion.imagen.alto, analisis.imagen.alto)
            }
        }
    }

    func testElVerificadorDetectaElCodigoSiSeDesactivaSuZona() throws {
        for archivo in Self.tarjetas {
            let analisis = Analizador.analizar(try imagen(archivo))
            var zonas = analisis.zonas
            for indice in zonas.indices where zonas[indice].origen == .codigo { zonas[indice].activa = false }
            let publicacion = try Publicador.publicarAhora(analisis.imagen, zonas: zonas, documento: analisis.documento)
            XCTAssertTrue(publicacion.verificacion.quedaCodigo, archivo)
            XCTAssertFalse(publicacion.verificacion.limpio, archivo)
            XCTAssertFalse(publicacion.verificacion.zonasPorTapar.isEmpty, archivo)
        }
    }

    func testLaFotoGiradaTapaElCodigo() throws {
        print("VISION girada: \(LectorCodigos().leerConDetalle(try imagen("tarjeta-B-girada.jpg")).estrategia)")
        let analisis = Analizador.analizar(try imagen("tarjeta-B-girada.jpg"))
        XCTAssertEqual(analisis.documento?.textoBruto, try muestra("tarjeta-B-girada.jpg").cadena)
        let publicacion = try Publicador.publicarAhora(
            analisis.imagen, zonas: analisis.zonas, documento: analisis.documento)
        XCTAssertEqual(publicacion.verificacion.codigos, [])
    }

    /// Una imagen entera tapada no debe parecer un código ni texto sensible.
    func testLoTapadoNoDaFalsosPositivos() throws {
        let analisis = Analizador.analizar(try imagen("tarjeta-B.png"))
        let todo = ZonaTapada(rect: CGRect(x: 0, y: 0, width: 1, height: 1), origen: .manual)
        let publicacion = try Publicador.publicarAhora(analisis.imagen, zonas: [todo], documento: analisis.documento)
        XCTAssertEqual(publicacion.verificacion.codigos, [])
        XCTAssertEqual(publicacion.verificacion.textos, [])
    }

    /// Comprueba los píxeles: en la zona solo hay negro opaco, y la zona está donde debe.
    func testElRellenoEsOpacoYEstaEnSuSitio() throws {
        let original = try imagen("tarjeta-B.png")
        let rect = CGRect(x: 0.6, y: 0.1, width: 0.3, height: 0.5)
        let tapada = try XCTUnwrap(Renderizador.tapar(original, zonas: [
            ZonaTapada(rect: rect, origen: .manual),
            ZonaTapada(rect: CGRect(x: 0, y: 0.6, width: 0.3, height: 0.3), origen: .manual, activa: false)
        ]))
        let antes = try pixeles(original), despues = try pixeles(tapada)
        let zona = ZonaTapada(rect: rect, origen: .manual).rectEnPixeles(ancho: tapada.ancho, alto: tapada.alto)
        var tonos = Set<UInt8>(), cambiadosFuera = 0
        for y in 0..<tapada.alto {
            for x in 0..<tapada.ancho {
                let i = (y * tapada.ancho + x) * 4
                if zona.contains(CGPoint(x: x, y: y)) {
                    tonos.formUnion(despues[i..<(i + 3)])
                } else if abs(Int(antes[i]) - Int(despues[i])) > 2 {
                    cambiadosFuera += 1
                }
            }
        }
        XCTAssertEqual(tonos, [0])
        XCTAssertEqual(cambiadosFuera, 0)
    }

    private func pixeles(_ imagen: ImagenTarjeta) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: imagen.ancho * imagen.alto * 4)
        let espacio = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { memoria in
            let contexto = try XCTUnwrap(CGContext(
                data: memoria.baseAddress, width: imagen.ancho, height: imagen.alto, bitsPerComponent: 8,
                bytesPerRow: imagen.ancho * 4, space: espacio, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            contexto.draw(imagen.cgImage, in: CGRect(x: 0, y: 0, width: imagen.ancho, height: imagen.alto))
        }
        return bytes
    }

    func testLosTemporalesSeBorran() throws {
        let paisaje = try imagen("sin-codigo.png")
        let publicacion = try Publicador.publicarAhora(paisaje, zonas: [], documento: nil)
        let url = try Publicador.escribirTemporal(publicacion)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        Publicador.borrarTemporales()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    // MARK: Historial

    @MainActor
    func testElHistorialGuardaListaYBorraSinDatosIdentificativos() throws {
        let documento = try BCBPDecodificador.decodificar(
            try XCTUnwrap(muestra("tarjeta-C.png").cadena), referencia: Date())
        let almacen = try AlmacenHistorial(enMemoria: true)
        let guardados = try almacen.guardar(documento)
        XCTAssertEqual(guardados.count, 2)
        XCTAssertEqual(Set(try almacen.todos()), Set(guardados))
        XCTAssertEqual(try almacen.totales().aeropuertos, 3)
        let propiedades = try XCTUnwrap(almacen.contenedor.schema.entities.first).properties.map(\.name)
        XCTAssertEqual(Set(propiedades), RegistroVuelo.propiedadesPermitidas)
        try almacen.borrar(id: guardados[0].id)
        XCTAssertEqual(try almacen.todos(), [guardados[1]])
        try almacen.borrarTodo()
        XCTAssertEqual(try almacen.todos(), [])
    }
}
