import CelosiaKit
import Foundation

/// Tarjetas ficticias incluidas en la app. Personas y reservas inventadas.
struct Muestra: Identifiable, Equatable, Sendable {
    /// «a», «b», «c» o «d».
    let id: String
    let origen: String
    let destino: String

    var recurso: String { "tarjeta-" + id.uppercased() }

    static let todas = [
        Muestra(id: "a", origen: "MAD", destino: "LPA"),
        Muestra(id: "b", origen: "LPA", destino: "LHR"),
        Muestra(id: "c", origen: "BCN", destino: "FRA"),
        Muestra(id: "d", origen: "MAD", destino: "LPA")
    ]

    func datos(en paquete: Bundle = .main) -> Data? {
        paquete.url(forResource: recurso, withExtension: "png").flatMap { try? Data(contentsOf: $0) }
    }
}
