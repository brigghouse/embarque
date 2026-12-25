#if canImport(CoreGraphics) && canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO

/// Pinta las zonas activas con un relleno **opaco** sobre un lienzo nuevo y codifica desde cero.
/// Nunca desenfoca ni pixela, y no copia metadatos ni perfil de la imagen original.
public enum Renderizador {
    /// Imagen nueva, del mismo tamaño en píxeles, con las zonas activas tapadas.
    /// - Parameter trama: dibuja la celosía sobre el relleno (DISEÑO 11). Con `false` queda negro liso.
    public static func tapar(_ imagen: ImagenTarjeta, zonas: [ZonaTapada], trama: Bool = true) -> ImagenTarjeta? {
        let ancho = imagen.ancho, alto = imagen.alto
        guard let contexto = Lienzo.nuevo(ancho: ancho, alto: alto) else { return nil }
        contexto.draw(imagen.cgImage, in: CGRect(x: 0, y: 0, width: ancho, height: alto))
        // A partir de aquí se trabaja con el origen arriba a la izquierda, como las zonas.
        contexto.translateBy(x: 0, y: CGFloat(alto))
        contexto.scaleBy(x: 1, y: -1)
        contexto.setShouldAntialias(false)

        let paso = Trama.paso(ladoMenorImagen: CGFloat(min(ancho, alto)))
        let relleno = componentes(Trama.rellenoHex), liston = componentes(Trama.listonHex)
        for zona in zonas where zona.activa {
            let rect = zona.rectEnPixeles(ancho: ancho, alto: alto)
            guard rect.width >= 1, rect.height >= 1 else { continue }
            contexto.setFillColor(red: relleno.r, green: relleno.g, blue: relleno.b, alpha: 1)
            contexto.fill(rect)
            guard trama, Trama.cabe(en: rect, paso: paso) else { continue }
            contexto.saveGState()
            contexto.clip(to: rect)
            contexto.setStrokeColor(red: liston.r, green: liston.g, blue: liston.b, alpha: 1)
            contexto.setLineWidth(Trama.grosor(paso: paso))
            for segmento in Trama.segmentos(en: rect, paso: paso) {
                contexto.move(to: segmento.desde)
                contexto.addLine(to: segmento.hasta)
            }
            contexto.strokePath()
            contexto.restoreGState()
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

    private static func componentes(_ hex: UInt32) -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        (CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
    }
}
#endif
