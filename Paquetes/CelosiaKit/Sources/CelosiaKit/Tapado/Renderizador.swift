#if canImport(CoreGraphics) && canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO

/// Pinta las zonas activas de negro **opaco** sobre un lienzo nuevo y codifica desde cero.
/// Nunca desenfoca ni pixela, y no copia metadatos ni perfil de la imagen original.
public enum Renderizador {
    /// Imagen nueva, del mismo tamaño en píxeles, con las zonas activas tapadas.
    public static func tapar(_ imagen: ImagenTarjeta, zonas: [ZonaTapada]) -> ImagenTarjeta? {
        let ancho = imagen.ancho, alto = imagen.alto
        guard let contexto = Lienzo.nuevo(ancho: ancho, alto: alto) else { return nil }
        contexto.draw(imagen.cgImage, in: CGRect(x: 0, y: 0, width: ancho, height: alto))
        // A partir de aquí se trabaja con el origen arriba a la izquierda, como las zonas.
        contexto.translateBy(x: 0, y: CGFloat(alto))
        contexto.scaleBy(x: 1, y: -1)
        contexto.setShouldAntialias(false)

        contexto.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        for zona in zonas where zona.activa {
            contexto.fill(zona.rectEnPixeles(ancho: ancho, alto: alto))
        }
        guard let salida = contexto.makeImage() else { return nil }
        return ImagenTarjeta(cgImage: salida)
    }

    /// JPEG o PNG codificado desde cero y sin bloques de metadatos.
    public static func codificar(_ imagen: ImagenTarjeta, formato: FormatoExportacion) -> Data? {
        let salida = NSMutableData()
        guard let destino = CGImageDestinationCreateWithData(
            salida as CFMutableData, formato.tipoUniforme as CFString, 1, nil
        ) else { return nil }
        var propiedades: [CFString: Any] = [:]
        if case .jpeg(let calidad) = formato {
            propiedades[kCGImageDestinationLossyCompressionQuality] = min(max(calidad, 0), 1)
        }
        CGImageDestinationAddImage(destino, imagen.cgImage, propiedades as CFDictionary)
        guard CGImageDestinationFinalize(destino) else { return nil }
        return Metadatos.limpiar(salida as Data)
    }
}
#endif
