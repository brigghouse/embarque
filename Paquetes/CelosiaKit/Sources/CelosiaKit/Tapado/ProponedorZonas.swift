#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Propone qué tapar: cada código encontrado y cada texto impreso que repite un valor sensible
/// del código. El usuario puede desactivar propuestas y añadir zonas a mano.
public enum ProponedorZonas {
    /// Fracción del ancho y del alto que se añade por cada lado a la caja del código (PLAN 7, regla 3).
    public static let margenCodigo: CGFloat = 0.06
    /// Margen del texto, como fracción de la altura de la línea y en todos los lados.
    public static let margenTexto: CGFloat = 0.18

    /// - Parameters:
    ///   - documento: la tarjeta decodificada; sin ella solo se proponen los códigos.
    ///   - tamano: tamaño de la imagen en píxeles (para que el margen del texto sea igual en horizontal y vertical).
    public static func proponer(
        lecturas: [LecturaCodigo], textos: [TextoReconocido], documento: BCBPDocumento?,
        tamano: CGSize = CGSize(width: 1, height: 1)
    ) -> [ZonaTapada] {
        var zonas: [ZonaTapada] = lecturas.map { lectura in
            ZonaTapada(rect: Geometria.ampliar(lectura.caja, fraccion: margenCodigo), origen: .codigo)
        }
        guard let documento else { return zonas }

        let valores = ValoresSensibles.de(documento)
        var deTexto: [(item: Int, rect: CGRect)] = []
        for linea in textos {
            for coincidencia in BuscadorDeValores.buscar(valores, en: linea) {
                deTexto.append((coincidencia.valor.item, ampliarTexto(coincidencia.caja, tamano: tamano)))
            }
        }
        // Las coincidencias que se pisan (apellido y nombre completo, billete con y sin prefijo) se funden.
        var fundidas: [(item: Int, rect: CGRect)] = []
        for candidata in deTexto.sorted(by: { Geometria.area($0.rect) > Geometria.area($1.rect) }) {
            if let indice = fundidas.firstIndex(where: {
                Geometria.fraccion(de: candidata.rect, dentroDe: $0.rect) > 0.5
            }) {
                fundidas[indice].rect = fundidas[indice].rect.union(candidata.rect)
            } else {
                fundidas.append(candidata)
            }
        }
        // De arriba abajo y de izquierda a derecha, para que la lista «qué se tapa» tenga un orden estable.
        fundidas.sort { ($0.rect.minY, $0.rect.minX) < ($1.rect.minY, $1.rect.minX) }
        for zona in fundidas where !zonas.contains(where: {
            $0.origen == .codigo && Geometria.fraccion(de: zona.rect, dentroDe: $0.rect) > 0.9
        }) {
            zonas.append(ZonaTapada(rect: zona.rect, origen: .texto(item: zona.item)))
        }
        return zonas
    }

    static func ampliarTexto(_ caja: CGRect, tamano: CGSize) -> CGRect {
        let ancho = max(tamano.width, 1), alto = max(tamano.height, 1)
        let margenPixeles = caja.height * alto * margenTexto
        return Geometria.recortar(caja.insetBy(dx: -margenPixeles / ancho, dy: -margenPixeles / alto))
    }
}
