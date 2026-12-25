#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Geometría de la celosía que se pinta sobre el relleno opaco de cada zona (DISEÑO, sección 11).
/// Es decoración: debajo siempre hay un relleno opaco, así que no deja ver nada de la imagen.
public enum Trama {
    /// Relleno de la zona, `#0B0B0B`.
    public static let rellenoHex: UInt32 = 0x0B0B0B
    /// Listones, `#2B2B2B`.
    public static let listonHex: UInt32 = 0x2B2B2B

    /// Separación horizontal entre listones paralelos, en píxeles de la imagen.
    public static func paso(ladoMenorImagen: CGFloat) -> CGFloat {
        max(12, (ladoMenorImagen / 60).rounded())
    }

    public static func grosor(paso: CGFloat) -> CGFloat { paso / 8 }

    /// La trama solo se dibuja en zonas cuyo lado menor mide al menos tres pasos.
    public static func cabe(en rect: CGRect, paso: CGFloat) -> Bool {
        min(rect.width, rect.height) >= 3 * paso
    }

    /// Listones a +45° y −45° que cruzan `rect` (en píxeles). Están anclados al origen de la imagen,
    /// de modo que dos zonas vecinas continúan el mismo dibujo. Hay que recortar el trazo a `rect`.
    public static func segmentos(en rect: CGRect, paso: CGFloat) -> [(desde: CGPoint, hasta: CGPoint)] {
        guard paso > 0, rect.width > 0, rect.height > 0 else { return [] }
        var segmentos: [(CGPoint, CGPoint)] = []
        // Familia x − y = k·paso (baja hacia la derecha).
        var k = ((rect.minX - rect.maxY) / paso).rounded(.down)
        while k * paso <= rect.maxX - rect.minY {
            let c = k * paso
            segmentos.append((CGPoint(x: rect.minX, y: rect.minX - c), CGPoint(x: rect.maxX, y: rect.maxX - c)))
            k += 1
        }
        // Familia x + y = k·paso (sube hacia la derecha).
        k = ((rect.minX + rect.minY) / paso).rounded(.down)
        while k * paso <= rect.maxX + rect.maxY {
            let c = k * paso
            segmentos.append((CGPoint(x: rect.minX, y: c - rect.minX), CGPoint(x: rect.maxX, y: c - rect.maxX)))
            k += 1
        }
        return segmentos
    }
}
