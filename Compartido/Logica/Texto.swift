import Foundation

/// Textos de `Localizable.xcstrings` por clave. Las vistas muestran siempre `String` ya resuelto,
/// así las claves dinámicas («riesgo.alto») y las fijas van por el mismo camino. Los textos de cada
/// campo no están aquí: los da `CatalogoCampos` del núcleo.
enum Texto {
    /// «es» o «en»: el idioma en que se está enseñando la app, no el del sistema.
    static let idioma = Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true ? "en" : "es"

    /// Para fechas y listas. Va con el idioma de los textos: con el del sistema, la extensión enseñaba
    /// «jun 21, 2026» debajo de textos en español.
    static let region: Locale = {
        if idioma == "es" { return Locale(identifier: "es_ES") }
        return Locale.current.language.languageCode == .english ? Locale.current : Locale(identifier: "en_GB")
    }()

    static func t(_ clave: String) -> String {
        NSLocalizedString(clave, comment: "")
    }

    static func t(_ clave: String, _ argumentos: CVarArg...) -> String {
        String(format: NSLocalizedString(clave, comment: ""), locale: region, arguments: argumentos)
    }

    /// «K9QF3M» → «K 9 Q F 3 M», para que VoiceOver lea los códigos letra a letra.
    static func deletreado(_ texto: String) -> String {
        texto.map { $0 == " " ? "," : String($0) }.joined(separator: " ")
    }
}
