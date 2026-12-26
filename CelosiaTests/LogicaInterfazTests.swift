import CelosiaKit
import CoreGraphics
import UniformTypeIdentifiers
import XCTest
@testable import Celosia

/// Lógica de la interfaz: veredicto, medidor, lienzo, deshacer, pegado, textos y extractor.
final class LogicaInterfazTests: XCTestCase {
    private static let vectorA = "M1MUESTRA/ANA         ETRZ7K2 MADLPAXX 9041 045Y014C0027 000"

    private func documentoA() throws -> BCBPDocumento { try BCBPDecodificador.decodificar(Self.vectorA) }

    private func codigo() -> LecturaCodigo {
        LecturaCodigo(carga: "x", simbologia: .qr, esquinas: [.zero, CGPoint(x: 0.5, y: 0.5)])
    }

    // MARK: Veredicto (seguridad)

    func testLoQueNoSePudoComprobarNuncaPasaPorLimpio() {
        for resultado in [
            ResultadoVerificacion(codigoComprobado: false),
            ResultadoVerificacion(textoComprobado: false),
            ResultadoVerificacion(textoComprobado: false, codigoComprobado: false)
        ] {
            for hayDocumento in [true, false] {
                let veredicto = Veredicto(resultado, hayDocumento: hayDocumento)
                XCTAssertEqual(veredicto, .sinComprobar)
                XCTAssertFalse(veredicto.permiteCompartir)
            }
        }
    }

    func testSoloLimpioPermiteCompartir() {
        XCTAssertTrue(Veredicto(ResultadoVerificacion(), hayDocumento: true).permiteCompartir)
        XCTAssertEqual(Veredicto(ResultadoVerificacion(), hayDocumento: false), .limpioSoloCodigos)
        XCTAssertFalse(Veredicto.limpioSoloCodigos.permiteCompartir, "Sin leer la tarjeta no se da por buena")
        XCTAssertFalse(Veredicto.quedaCodigo.admiteConfirmacion, "Con un código legible no hay salida")
        XCTAssertTrue(Veredicto.sinComprobar.admiteConfirmacion)
        XCTAssertEqual(Veredicto(ResultadoVerificacion(codigos: [codigo()]), hayDocumento: true), .quedaCodigo)
        // Un código a la vista pesa más que no haber podido mirar el texto.
        XCTAssertEqual(
            Veredicto(ResultadoVerificacion(codigos: [codigo()], textoComprobado: false), hayDocumento: true), .quedaCodigo
        )
        let conMetadatos = Veredicto(ResultadoVerificacion(metadatos: ["Exif"]), hayDocumento: true)
        XCTAssertEqual(conMetadatos, .metadatos)
        XCTAssertFalse(conMetadatos.permiteCompartir)
    }

    func testUnFicheroIlegibleQuedaSinComprobar() {
        let resultado = Verificador().verificar(datos: Data("no es una imagen".utf8), documento: nil)
        XCTAssertEqual(Veredicto(resultado, hayDocumento: true), .sinComprobar)
    }

    // MARK: Conmutador de apps

    @MainActor
    func testLaPersianaTapaTodaLaPantalla() throws {
        Persiana.compartida.bajar()
        let ventana = try XCTUnwrap(Persiana.compartida.ventana)
        XCTAssertFalse(ventana.isHidden)
        XCTAssertGreaterThan(ventana.windowLevel, .alert)
        XCTAssertEqual(ventana.rootViewController?.view.isOpaque, true)
        XCTAssertEqual(ventana.rootViewController?.view.backgroundColor?.cgColor.alpha, 1)
        Persiana.compartida.subir()
        XCTAssertNil(Persiana.compartida.ventana)
    }

    // MARK: Fechas

    func testLaFechaVaEnElIdiomaDeLosTextos() throws {
        let fecha = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-06-21T12:00:00Z"))
        XCTAssertEqual(Formato.fechaLarga(fecha), Texto.idioma == "es" ? "21 jun 2026" : Formato.fechaLarga(fecha))
    }

    // MARK: Medidor

    func testElMedidorCuentaLoMismoQueElNucleo() throws {
        let documento = try documentoA()
        let marcas = Exposicion.marcas(documento)
        let resumen = ResumenExposicion(documento)
        XCTAssertEqual(marcas.filter(\.alto).count, resumen.altos)
        XCTAssertEqual(marcas.filter { !$0.alto }.count, resumen.medios)
        XCTAssertFalse(marcas.contains(where: \.tapado))
    }

    func testLaRutaYLaFechaNuncaSeDanPorTapadas() throws {
        let marcas = Exposicion.marcas(try documentoA(), verificacion: ResultadoVerificacion())
        XCTAssertTrue(marcas.filter(\.alto).allSatisfy(\.tapado))
        XCTAssertFalse(marcas.filter { !$0.alto }.contains(where: \.tapado))
    }

    func testSinComprobarNingunRomboSeCierra() throws {
        let marcas = Exposicion.marcas(try documentoA(), verificacion: ResultadoVerificacion(codigoComprobado: false))
        XCTAssertFalse(marcas.contains(where: \.tapado))
    }

    // MARK: Lienzo

    private let lienzo = GeometriaLienzo(lienzo: CGSize(width: 390, height: 400), imagen: CGSize(width: 1600, height: 700))

    func testDePantallaAImagenYVuelta() {
        let geometria = lienzo.ampliada(por: 2.5, en: CGPoint(x: 100, y: 180))
        let rect = CGRect(x: 0.2, y: 0.3, width: 0.1, height: 0.2)
        let punto = geometria.enImagen(geometria.enPantalla(rect).origin)
        XCTAssertEqual(punto.x, 0.2, accuracy: 0.0001)
        XCTAssertEqual(punto.y, 0.3, accuracy: 0.0001)
    }

    func testLaAmpliacionTieneTopeYLaImagenNoSePierde() {
        let grande = lienzo.ampliada(por: 100, en: CGPoint(x: 195, y: 200))
        XCTAssertEqual(grande.ampliacion, GeometriaLienzo.ampliacionMaxima)
        var lejos = grande
        lejos.desplazamiento = CGSize(width: 99_999, height: -99_999)
        let marco = lejos.limitada().marco
        XCTAssertTrue(marco.intersects(CGRect(x: 0, y: 0, width: 390, height: 400)))
        XCTAssertEqual(grande.ampliada(por: 0.001, en: .zero).desplazamiento, .zero)
    }

    func testLasZonasNoSalenDeLaImagenNiBajanDelMinimo() {
        let minimo = CGSize(width: 0.1, height: 0.1)
        let rects = [
            FormaZona.entre(CGPoint(x: 0.98, y: 0.98), CGPoint(x: 1.5, y: 0.99), minimo: minimo),
            FormaZona.entre(CGPoint(x: 0.5, y: 0.5), CGPoint(x: -1, y: 0.51), minimo: minimo),
            FormaZona.movida(CGRect(x: 0.5, y: 0.5, width: 0.3, height: 0.3), dx: 2, dy: -2),
            FormaZona.escalada(CGRect(x: 0, y: 0, width: 0.2, height: 0.2), por: 0.01, minimo: minimo),
            FormaZona.escalada(CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5), por: 9, minimo: minimo)
        ]
        for rect in rects {
            XCTAssertTrue(CGRect(x: -0.0001, y: -0.0001, width: 1.0002, height: 1.0002).contains(rect), "\(rect)")
            XCTAssertGreaterThanOrEqual(rect.width, 0.0999)
            XCTAssertGreaterThanOrEqual(rect.height, 0.0999)
        }
    }

    // MARK: Editor

    @MainActor
    private func trabajo(_ zonas: [ZonaTapada]) throws -> TrabajoTapado {
        let contexto = try XCTUnwrap(CGContext(
            data: nil, width: 700, height: 700, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        return TrabajoTapado(imagen: ImagenTarjeta(cgImage: try XCTUnwrap(contexto.makeImage())), documento: nil, zonas: zonas)
    }

    @MainActor
    func testDeshacerDevuelveCadaCambio() throws {
        let codigo = ZonaTapada(rect: CGRect(x: 0, y: 0, width: 0.5, height: 0.5), origen: .codigo)
        let trabajo = try trabajo([codigo])
        trabajo.activar(codigo.id, false)
        let nueva = trabajo.anadir(CGRect(x: 0.6, y: 0.6, width: 0.2, height: 0.2))
        trabajo.quitar(nueva)
        XCTAssertEqual(trabajo.zonas.count, 1)
        trabajo.deshacer()
        XCTAssertEqual(trabajo.zonas.count, 2)
        trabajo.deshacer()
        trabajo.deshacer()
        XCTAssertEqual(trabajo.zonas, [codigo])
        XCTAssertFalse(trabajo.puedeDeshacer)
    }

    @MainActor
    func testVolverATaparReactivaLaZonaEnVezDeDuplicarla() throws {
        let codigo = ZonaTapada(rect: CGRect(x: 0.1, y: 0.1, width: 0.5, height: 0.5), origen: .codigo, activa: false)
        let trabajo = try trabajo([codigo])
        trabajo.taparPendientes([
            ZonaTapada(rect: CGRect(x: 0.2, y: 0.2, width: 0.2, height: 0.2), origen: .codigo),
            ZonaTapada(rect: CGRect(x: 0.8, y: 0.8, width: 0.1, height: 0.1), origen: .texto(item: 7))
        ])
        XCTAssertEqual(trabajo.zonas.count, 2)
        XCTAssertTrue(trabajo.zonas.allSatisfy(\.activa))
        XCTAssertEqual(trabajo.seleccion, codigo.id)
    }

    // MARK: Pegar

    func testValidarElTextoPegado() {
        XCTAssertEqual(ValidacionPegado.validar("  \n"), .vacio)
        guard case .valido(let documento) = ValidacionPegado.validar(Self.vectorA + "\n") else {
            return XCTFail("La muestra A tiene que valer")
        }
        XCTAssertNotNil(documento.tramos.first?.fechaDeducida)
        for malo in ["M1CORTO", "https://example.com", "M9" + String(repeating: " ", count: 60) + "X"] {
            guard case .error(let mensaje) = ValidacionPegado.validar(malo) else { return XCTFail(malo) }
            XCTAssertFalse(mensaje.contains("error.pegar"), "Falta el texto: \(mensaje)")
        }
    }

    // MARK: Textos y recursos

    func testTodasLasClavesEstanEnLosDosIdiomasConLosMismosHuecos() throws {
        func tabla(_ idioma: String) throws -> [String: String] {
            let url = try XCTUnwrap(Bundle.main.url(
                forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: idioma
            ))
            return try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String])
        }
        func huecos(_ texto: String) -> [String] {
            ["%lld", "%@", "%1$lld", "%2$lld", "%3$lld", "%1$@", "%2$@"].filter(texto.contains)
        }
        let es = try tabla("es"), en = try tabla("en")
        XCTAssertGreaterThan(es.count, 150)
        XCTAssertEqual(Set(es.keys), Set(en.keys))
        for (clave, texto) in es { XCTAssertEqual(huecos(texto), huecos(en[clave] ?? ""), clave) }
    }

    func testCiudadesDeLosAeropuertosDeLasMuestras() {
        XCTAssertEqual(Aeropuertos.ciudad("MAD", idioma: "es"), "Madrid")
        XCTAssertEqual(Aeropuertos.ciudad("LHR", idioma: "es"), "Londres")
        XCTAssertEqual(Aeropuertos.ciudad("LHR", idioma: "en"), "London")
        XCTAssertNil(Aeropuertos.ciudad("ZZZ"))
        for muestra in Muestra.todas { XCTAssertNotNil(muestra.datos(), muestra.id) }
    }

    // MARK: Extensión de compartir

    func testElExtractorSacaImagenesYPDF() async throws {
        let png = try XCTUnwrap(Muestra.todas[0].datos())
        let imagen = NSItemProvider(item: png as NSData, typeIdentifier: UTType.png.identifier)
        let extraida = try await ExtractorCompartido.datos(de: [NSItemProvider(object: "texto" as NSString), imagen])
        XCTAssertEqual(extraida, png)
        let url = try XCTUnwrap(Bundle.main.url(forResource: "tarjeta-A", withExtension: "pdf"))
        let pdf = try await ExtractorCompartido.datos(de: [try XCTUnwrap(NSItemProvider(contentsOf: url))])
        XCTAssertTrue(ClasificadorLectura.esPDF(pdf))
        do {
            _ = try await ExtractorCompartido.datos(de: [NSItemProvider(object: "texto" as NSString)])
            XCTFail("Un texto no es una imagen")
        } catch {
            XCTAssertEqual(error as? ErrorImportacion, .ilegible)
        }
    }

    @MainActor
    func testLaImagenReducidaDeLaExtensionSeSigueLeyendo() async throws {
        let lectura = Lectura()
        let datos = Muestra.todas[1].datos()
        await lectura.analizar(ladoMaximo: 1200) { datos }
        XCTAssertNil(lectura.fallo)
        XCTAssertEqual(lectura.analisis?.imagen.ancho, 1200)
        XCTAssertEqual(lectura.analisis?.documento?.tramos.first?.destino, "LHR")
    }
}
