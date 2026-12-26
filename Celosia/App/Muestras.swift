import CelosiaKit
import CoreGraphics
import Foundation
import ImageIO

/// Tarjetas ficticias incluidas en la app. Personas, reservas y aerolínea inventadas.
struct Muestra: Identifiable, Equatable, Sendable {
    /// «a», «b», «c» o «d».
    let id: String
    let origen: String
    let destino: String

    var recurso: String { "tarjeta-" + id.uppercased() }

    /// La que más datos lleva, primero.
    static let todas = [
        Muestra(id: "b", origen: "LPA", destino: "LHR"),
        Muestra(id: "c", origen: "BCN", destino: "FRA"),
        Muestra(id: "a", origen: "MAD", destino: "LPA"),
        Muestra(id: "d", origen: "MAD", destino: "LPA")
    ]

    var nombre: String {
        Texto.t("resultado.ruta.a11y", Aeropuertos.ciudad(origen) ?? origen, Aeropuertos.ciudad(destino) ?? destino)
    }

    func datos(en paquete: Bundle = .main) -> Data? {
        paquete.url(forResource: recurso, withExtension: "png").flatMap { try? Data(contentsOf: $0) }
    }

    /// Copia reducida para Inicio y la bienvenida.
    func miniatura(lado: Int) -> CGImage? {
        guard let url = Bundle.main.url(forResource: recurso, withExtension: "png"),
              let fuente = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(fuente, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: lado
        ] as CFDictionary)
    }

    /// Dónde están el código y los datos sensibles, del mismo fichero que usan las pruebas.
    func cajas() -> [CGRect] {
        struct Caja: Decodable {
            let x, y, ancho, alto: Double
            var rect: CGRect { CGRect(x: x, y: y, width: ancho, height: alto) }
        }
        struct Dato: Decodable { let caja: Caja }
        struct Entrada: Decodable { let cajaCodigo: Caja?; let textoSensible: [Dato]? }
        struct Fichero: Decodable { let muestras: [String: Entrada] }
        guard let url = Bundle.main.url(forResource: "muestras", withExtension: "json"),
              let datos = try? Data(contentsOf: url),
              let entrada = try? JSONDecoder().decode(Fichero.self, from: datos).muestras[recurso + ".png"] else { return [] }
        return (entrada.textoSensible ?? []).map(\.caja.rect) + [entrada.cajaCodigo?.rect].compactMap { $0 }
    }
}
