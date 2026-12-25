import Foundation

/// Inspecciona y limpia los bloques de metadatos de un JPEG o un PNG, byte a byte.
///
/// El renderizador ya dibuja sobre un lienzo nuevo, sin copiar nada de la original; esto es la
/// segunda barrera: quita cualquier bloque EXIF, XMP, IPTC o de comentario que el codificador del
/// sistema añada por su cuenta, y permite al verificador comprobar que no queda ninguno.
public enum Metadatos {
    /// Nombres de los bloques de metadatos presentes (`EXIF`, `XMP`, `IPTC`, `COM`, `tEXt`...).
    /// Vacío si el archivo no lleva ninguno. El perfil de color no cuenta: no dice nada del usuario.
    public static func encontrados(en datos: Data) -> [String] {
        let bytes = [UInt8](datos)
        if esJPEG(bytes) { return recorrerJPEG(bytes).metadatos }
        if esPNG(bytes) { return recorrerPNG(bytes).metadatos }
        return []
    }

    /// El mismo archivo sin bloques de metadatos. Los píxeles no se tocan.
    public static func limpiar(_ datos: Data) -> Data {
        let bytes = [UInt8](datos)
        if esJPEG(bytes) { return Data(recorrerJPEG(bytes).limpio) }
        if esPNG(bytes) { return Data(recorrerPNG(bytes).limpio) }
        return datos
    }

    // MARK: JPEG

    static func esJPEG(_ bytes: [UInt8]) -> Bool {
        bytes.count >= 4 && bytes[0] == 0xFF && bytes[1] == 0xD8
    }

    private static func recorrerJPEG(_ bytes: [UInt8]) -> (limpio: [UInt8], metadatos: [String]) {
        var limpio: [UInt8] = [0xFF, 0xD8]
        var metadatos: [String] = []
        var posicion = 2
        while posicion + 4 <= bytes.count {
            guard bytes[posicion] == 0xFF else { break }
            let marca = bytes[posicion + 1]
            // Relleno entre segmentos.
            if marca == 0xFF { posicion += 1; continue }
            // A partir del inicio de la imagen comprimida (SOS) ya no hay segmentos que revisar.
            if marca == 0xDA || marca == 0xD9 { break }
            let longitud = Int(bytes[posicion + 2]) << 8 | Int(bytes[posicion + 3])
            let fin = posicion + 2 + longitud
            guard longitud >= 2, fin <= bytes.count else { break }
            let cuerpo = bytes[(posicion + 4)..<fin]
            if let nombre = nombreDeMetadatoJPEG(marca: marca, cuerpo: cuerpo) {
                metadatos.append(nombre)
            } else {
                limpio.append(contentsOf: bytes[posicion..<fin])
            }
            posicion = fin
        }
        limpio.append(contentsOf: bytes[min(posicion, bytes.count)...])
        return (limpio, metadatos)
    }

    /// `nil` si el segmento hace falta para mostrar la imagen (tablas, JFIF, perfil de color, Adobe).
    private static func nombreDeMetadatoJPEG(marca: UInt8, cuerpo: ArraySlice<UInt8>) -> String? {
        func empieza(_ texto: String) -> Bool { cuerpo.starts(with: Array(texto.utf8)) }
        switch marca {
        case 0xE0: return nil
        case 0xE1:
            if empieza("Exif") { return "EXIF" }
            if empieza("http://ns.adobe.com/x") { return "XMP" }
            return "APP1"
        case 0xE2: return empieza("ICC_PROFILE") ? nil : "APP2"
        case 0xED: return "IPTC"
        case 0xEE: return nil
        case 0xE3...0xEF: return "APP\(marca - 0xE0)"
        case 0xFE: return "COM"
        default: return nil
        }
    }

    // MARK: PNG

    private static let firmaPNG: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
    private static let trozosDeMetadatos: Set<String> = ["tEXt", "zTXt", "iTXt", "eXIf", "tIME"]

    static func esPNG(_ bytes: [UInt8]) -> Bool {
        bytes.count >= 8 && Array(bytes[0..<8]) == firmaPNG
    }

    private static func recorrerPNG(_ bytes: [UInt8]) -> (limpio: [UInt8], metadatos: [String]) {
        var limpio = firmaPNG
        var metadatos: [String] = []
        var posicion = 8
        while posicion + 12 <= bytes.count {
            let longitud = Int(bytes[posicion]) << 24 | Int(bytes[posicion + 1]) << 16
                | Int(bytes[posicion + 2]) << 8 | Int(bytes[posicion + 3])
            let fin = posicion + 12 + longitud
            guard fin <= bytes.count else { break }
            let tipo = String(decoding: bytes[(posicion + 4)..<(posicion + 8)], as: UTF8.self)
            if trozosDeMetadatos.contains(tipo) {
                metadatos.append(tipo)
            } else {
                limpio.append(contentsOf: bytes[posicion..<fin])
            }
            posicion = fin
            if tipo == "IEND" { break }
        }
        // Lo que no se pudo recorrer (archivo truncado) se conserva tal cual.
        if posicion < bytes.count, limpio.suffix(12).prefix(8).suffix(4) != ArraySlice("IEND".utf8) {
            limpio.append(contentsOf: bytes[posicion...])
        }
        return (limpio, metadatos)
    }
}
