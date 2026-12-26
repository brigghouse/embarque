import Foundation

/// Argumentos de lanzamiento de las pruebas de interfaz. En la versión de la tienda no hacen nada.
enum Lanzamiento {
    /// Historial en memoria, preferencias de fábrica y sin bienvenida.
    static var pruebas: Bool { tiene("-pruebasUI") }
    static var conBienvenida: Bool { tiene("-conBienvenida") }
    /// Importa un recurso del paquete como si se hubiera elegido un archivo: `-importar sin-codigo.png`.
    static var importar: String? { valor("-importar") }
    /// Abre la hoja de compartir del sistema con una muestra, para probar la extensión.
    static var compartir: String? { valor("-compartir") }

    /// Fuerza el aspecto oscuro.
    static var oscuro: Bool { tiene("-oscuro") }
    /// La primera comprobación de la imagen final se da por no ejecutada, para ver esa pantalla.
    static var comprobacionFallida: Bool { tiene("-comprobacionFallida") }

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
