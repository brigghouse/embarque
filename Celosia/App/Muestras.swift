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

/// Argumentos de lanzamiento de las pruebas de interfaz. En la versión de la tienda no hacen nada.
enum Lanzamiento {
    /// Historial en memoria, preferencias de fábrica y sin bienvenida.
    static var pruebas: Bool { tiene("-pruebasUI") }
    static var conBienvenida: Bool { tiene("-conBienvenida") }
    /// Importa un recurso del paquete como si se hubiera elegido un archivo: `-importar sin-codigo.png`.
    static var importar: String? { valor("-importar") }
    /// Abre la hoja de compartir del sistema con una muestra, para probar la extensión.
    static var compartir: String? { valor("-compartir") }

    private static func tiene(_ argumento: String) -> Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(argumento)
        #else
        false
        #endif
    }

    private static func valor(_ argumento: String) -> String? {
        #if DEBUG
        let argumentos = ProcessInfo.processInfo.arguments
        guard let indice = argumentos.firstIndex(of: argumento), indice + 1 < argumentos.count else { return nil }
        return argumentos[indice + 1]
        #else
        return nil
        #endif
    }
}
