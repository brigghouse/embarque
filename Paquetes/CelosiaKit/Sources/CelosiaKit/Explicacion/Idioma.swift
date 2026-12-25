import Foundation

/// Idiomas de la app. El español es la base.
public enum Idioma: String, Sendable, CaseIterable, Codable {
    case es, en

    /// El idioma en que se está mostrando la app (la localización que eligió el sistema para el
    /// paquete principal). Todo lo que no sea inglés cae en español, igual que el catálogo de textos.
    public static var actual: Idioma {
        let preferida = Bundle.main.preferredLocalizations.first ?? "es"
        return preferida.lowercased().hasPrefix("en") ? .en : .es
    }
}

/// Un texto en los dos idiomas de la app.
public struct TextoBilingue: Equatable, Hashable, Sendable {
    public let es: String
    public let en: String

    public init(es: String, en: String) {
        self.es = es
        self.en = en
    }

    public func texto(_ idioma: Idioma = .actual) -> String {
        idioma == .en ? en : es
    }
}
