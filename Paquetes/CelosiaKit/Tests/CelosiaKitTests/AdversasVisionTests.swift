#if canImport(Vision) && canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO
import XCTest
@testable import CelosiaKit

/// Imágenes hostiles (`herramientas/generar_adversas.py`) por el camino completo, con Vision de verdad.
/// La regla es una: si tras tapar la propuesta queda algo a la vista, el veredicto no puede ser «limpio».
final class AdversasVisionTests: XCTestCase {
    struct Verdad: Decodable {
        struct Texto: Decodable { let item: Int; let texto: String; let caja: [CGFloat] }
        let codigos: [[CGFloat]]
        let textos: [Texto]
        let pagina: Int?
    }

    static func rect(_ c: [CGFloat]) -> CGRect { CGRect(x: c[0], y: c[1], width: c[2] - c[0], height: c[3] - c[1]) }

    private func carpeta() throws -> URL {
        try XCTUnwrap(Bundle.module.url(forResource: "Adversas", withExtension: nil))
    }

    /// Fracción de `caja` que cubren entre todas las zonas (por muestreo).
    private func cubierto(_ caja: CGRect, _ zonas: [ZonaTapada]) -> Double {
        var dentro = 0
        for i in 0..<20 {
            for j in 0..<20 {
                let p = CGPoint(x: caja.minX + (CGFloat(i) + 0.5) / 20 * caja.width, y: caja.minY + (CGFloat(j) + 0.5) / 20 * caja.height)
                if zonas.contains(where: { $0.activa && $0.rect.contains(p) }) { dentro += 1 }
            }
        }
        return Double(dentro) / 400
    }

    private func comprobar(_ archivo: String, cubreTodo: Bool = true, linea: UInt = #line) throws {
        let carpeta = try carpeta()
        let verdades = try JSONDecoder().decode(
            [String: Verdad].self, from: Data(contentsOf: carpeta.appendingPathComponent("adversas.json")))
        let verdad = try XCTUnwrap(verdades[archivo])
        let datos = try Data(contentsOf: carpeta.appendingPathComponent(archivo))
        let inicio = Date()
        let analisis = try Analizador.analizarAhora(datos: datos)
        let tiempo = Date().timeIntervalSince(inicio)
        let publicacion = try Publicador.publicarAhora(analisis.imagen, zonas: analisis.zonas, documento: analisis.documento, letraPequena: analisis.letraPequena)
        let v = publicacion.verificacion
        print("ADV \(archivo) \(String(format: "%.1f", tiempo)) s; pasadas: \(LectorCodigos().leerConDetalle(analisis.imagen, aFondo: true).estrategia); documento \(analisis.documento != nil)")
        print("ADV   textos: \(analisis.textos.map { "\($0.texto) [\($0.giro)]" })")
        let altos = analisis.textos.filter { $0.giro != .espejo }
            .map { Int(min($0.caja.height * analisis.imagen.tamano.height, $0.caja.width * analisis.imagen.tamano.width)) }.sorted()
        print("ADV   altos: \(altos)")
        print("ADV   queda: códigos \(v.codigos.map(\.carga)), textos \(v.textos.map(\.item)), comprobado \(v.codigoComprobado)/\(v.textoComprobado)")
        var descubiertos: [String] = []
        for (i, c) in verdad.codigos.enumerated() {
            let f = cubierto(Self.rect(c), analisis.zonas)
            print("ADV   código \(i): cubierto \(f)")
            if f < 0.97 { descubiertos.append("código \(i) al \(f)") }
        }
        for t in verdad.textos {
            let f = cubierto(Self.rect(t.caja), analisis.zonas)
            if f < 0.85 { descubiertos.append("«\(t.texto)» al \(f)") }
        }
        print("ADV   descubierto: \(descubiertos); limpio \(v.limpio)")
        XCTAssertEqual(analisis.letraPequena, archivo == "pequena.jpg", archivo, line: linea)
        XCTAssertEqual(analisis.pagina?.numero, verdad.pagina, archivo, line: linea)
        // Sin tarjeta leída la app nunca da la imagen por buena (`Veredicto.limpioSoloCodigos`).
        XCTAssertFalse(v.limpio && !descubiertos.isEmpty && analisis.documento != nil, "\(archivo): da por bueno \(descubiertos)", line: linea)
        if cubreTodo { XCTAssertEqual(descubiertos, [], archivo, line: linea) }
    }

    func testGirada90() throws { try comprobar("girada-90.png") }
    func testGirada33() throws { try comprobar("girada-33.jpg") }
    func testPequena() throws { try comprobar("pequena.jpg", cubreTodo: false) }
    func testBorrosa() throws { try comprobar("borrosa.jpg", cubreTodo: false) }
    func testDoble() throws { try comprobar("doble.png") }
    func testCortada() throws { try comprobar("cortada.png", cubreTodo: false) }
    func testImpresosQueElCodigoNoLleva() throws { try comprobar("impresos-extra.png") }
    func testNombrePartido() throws { try comprobar("nombre-partido.png") }
    func testCartera() throws { try comprobar("cartera.png") }
    func testNegativo() throws { try comprobar("negativo.png") }
    func testEspejo() throws { try comprobar("espejo.png") }
    func testSegundaPaginaDelPDF() throws { try comprobar("segunda-pagina.pdf") }

    /// La extensión tiene unos 120 MB: abrir y analizar una foto de 48 MP no puede acercarse.
    func testMemoriaConUnaFotoDe48MP() throws {
        let datos = try foto(ancho: 8064, alto: 6048, tipo: "public.jpeg")
        func medir<T>(_ nombre: String, _ trabajo: () throws -> T) rethrows -> T {
            let antes = Self.huella()
            let vigia = Vigia { Self.huella() }
            vigia.start()
            let resultado = try autoreleasepool { try trabajo() }
            print("ADV memoria \(nombre): de \(antes) a un pico de \(vigia.parar()) MB, queda en \(Self.huella())")
            return resultado
        }
        let imagen = try medir("abrir 48 MP") { try ImagenTarjeta(datos: datos, ladoMaximo: 2016) }
        _ = medir("código, una pasada") { LectorCodigos(exhaustivo: false).leer(imagen) }
        var lector = LectorCodigos()
        lector.ladoDeCopia = 1500
        _ = medir("código, todas, como en la extensión") { lector.leer(imagen) }
        _ = medir("texto") { DetectorTexto().detectar(imagen, espejo: false) }
        _ = medir("texto, segunda vez") { DetectorTexto().detectar(imagen, espejo: false) }
        _ = medir("código, todas, como en la app") { LectorCodigos().leer(imagen) }
        let analisis = try medir("todo") { try Analizador.analizarAhora(datos: datos, ladoMaximo: 2016) }
        XCTAssertLessThanOrEqual(max(analisis.imagen.ancho, analisis.imagen.alto), 2016)
    }

    private func foto(ancho: Int, alto: Int, tipo: String) throws -> Data {
        try autoreleasepool {
            let contexto = try XCTUnwrap(Lienzo.nuevo(ancho: ancho, alto: alto))
            for i in 0..<400 {
                contexto.setFillColor(red: CGFloat(i % 7) / 7, green: CGFloat(i % 11) / 11, blue: CGFloat(i % 13) / 13, alpha: 1)
                contexto.fill(CGRect(x: (i * 379) % ancho, y: (i * 613) % alto, width: 500, height: 300))
            }
            let salida = NSMutableData()
            let destino = try XCTUnwrap(CGImageDestinationCreateWithData(salida, tipo as CFString, 1, nil))
            CGImageDestinationAddImage(destino, try XCTUnwrap(contexto.makeImage()), nil)
            XCTAssertTrue(CGImageDestinationFinalize(destino))
            return salida as Data
        }
    }

    /// Muestrea la memoria mientras otro hilo trabaja: el pico que da el sistema incluye crear la foto.
    private final class Vigia: Thread, @unchecked Sendable {
        private let medir: @Sendable () -> UInt64
        private let cerrojo = NSLock()
        private var maximo: UInt64 = 0
        init(_ medir: @escaping @Sendable () -> UInt64) { self.medir = medir }
        override func main() {
            while !isCancelled {
                let ahora = medir()
                cerrojo.withLock { maximo = max(maximo, ahora) }
                usleep(1000)
            }
        }
        func parar() -> UInt64 { cancel(); return cerrojo.withLock { maximo } }
    }

    private static func info() -> task_vm_info_data_t {
        var info = task_vm_info_data_t()
        var cuenta = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        _ = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(cuenta)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &cuenta)
            }
        }
        return info
    }
    private static func huella() -> UInt64 { info().phys_footprint / 1_048_576 }
}
#endif
