import Foundation

/// Textos de `Localizable.xcstrings` por clave. Las vistas muestran siempre `String` ya resuelto,
/// así las claves dinámicas («riesgo.alto») y las fijas van por el mismo camino. Los textos de cada
/// campo no están aquí: los da `CatalogoCampos` del núcleo.
enum Texto {
    static func t(_ clave: String) -> String {
        NSLocalizedString(clave, comment: "")
    }

    static func t(_ clave: String, _ argumentos: CVarArg...) -> String {
        String(format: NSLocalizedString(clave, comment: ""), locale: Locale.current, arguments: argumentos)
    }

    /// «K9QF3M» → «K 9 Q F 3 M», para que VoiceOver lea los códigos letra a letra.
    static func deletreado(_ texto: String) -> String {
        texto.map { $0 == " " ? "," : String($0) }.joined(separator: " ")
    }
}
