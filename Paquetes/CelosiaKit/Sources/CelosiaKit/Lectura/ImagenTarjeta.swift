#if canImport(CoreGraphics) && canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO

/// La imagen de una tarjeta, en memoria y ya derecha (con la orientación EXIF aplicada).
/// Nunca se escribe en disco salvo al exportar.
public struct ImagenTarjeta: @unchecked Sendable {
    /// Lado mayor máximo, en píxeles. Una imagen más grande se reduce al abrirla.
    public static let ladoMaximo = 4096

    public let cgImage: CGImage

    public init(cgImage: CGImage) {
        self.cgImage = cgImage
    }

    public var ancho: Int { cgImage.width }
    public var alto: Int { cgImage.height }
    public var tamano: CGSize { CGSize(width: cgImage.width, height: cgImage.height) }

    /// Abre una imagen (JPEG, PNG, HEIC...) o la primera página de un PDF.
    /// - Throws: `ErrorImportacion`.
    public init(datos: Data) throws {
        if ClasificadorLectura.esPDF(datos) {
            self = try ImportadorPDF.primeraPagina(datos)
            return
        }
        guard let fuente = CGImageSourceCreateWithData(datos as CFData, nil),
              CGImageSourceGetCount(fuente) > 0 else { throw ErrorImportacion.ilegible }
        // La miniatura «siempre» aplica la orientación y limita el tamaño; no arrastra metadatos.
        let opciones: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.ladoMaximo
        ]
        guard let imagen = CGImageSourceCreateThumbnailAtIndex(fuente, 0, opciones as CFDictionary),
              imagen.width > 0, imagen.height > 0 else { throw ErrorImportacion.ilegible }
        self.init(cgImage: imagen)
    }
}

enum Lienzo {
    /// Lienzo nuevo en sRGB, sin canal alfa y con fondo blanco. No hereda nada de ninguna imagen.
    static func nuevo(ancho: Int, alto: Int) -> CGContext? {
        guard ancho > 0, alto > 0, let espacio = CGColorSpace(name: CGColorSpace.sRGB),
              let contexto = CGContext(
                  data: nil, width: ancho, height: alto, bitsPerComponent: 8, bytesPerRow: 0,
                  space: espacio, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else { return nil }
        contexto.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        contexto.fill(CGRect(x: 0, y: 0, width: ancho, height: alto))
        return contexto
    }
}

/// Convierte la primera página de un PDF en imagen, a 300 ppp (sin pasar de `ImagenTarjeta.ladoMaximo`).
public enum ImportadorPDF {
    /// - Throws: `ErrorImportacion`.
    public static func primeraPagina(_ datos: Data, puntosPorPulgada: CGFloat = 300) throws -> ImagenTarjeta {
        guard let proveedor = CGDataProvider(data: datos as CFData),
              let documento = CGPDFDocument(proveedor) else { throw ErrorImportacion.ilegible }
        if documento.isEncrypted, !documento.isUnlocked, !documento.unlockWithPassword("") {
            throw ErrorImportacion.pdfProtegido
        }
        guard documento.numberOfPages >= 1, let pagina = documento.page(at: 1) else {
            throw ErrorImportacion.ilegible
        }
        let caja = pagina.getBoxRect(.cropBox)
        let girada = abs(Int(pagina.rotationAngle)) % 180 == 90
        let anchoPuntos = girada ? caja.height : caja.width
        let altoPuntos = girada ? caja.width : caja.height
        guard anchoPuntos > 1, altoPuntos > 1 else { throw ErrorImportacion.ilegible }
        let escala = min(puntosPorPulgada / 72, CGFloat(ImagenTarjeta.ladoMaximo) / max(anchoPuntos, altoPuntos))
        let ancho = Int((anchoPuntos * escala).rounded())
        let alto = Int((altoPuntos * escala).rounded())
        guard let contexto = Lienzo.nuevo(ancho: ancho, alto: alto) else { throw ErrorImportacion.ilegible }
        contexto.scaleBy(x: escala, y: escala)
        contexto.concatenate(pagina.getDrawingTransform(
            .cropBox, rect: CGRect(x: 0, y: 0, width: anchoPuntos, height: altoPuntos),
            rotate: 0, preserveAspectRatio: true
        ))
        contexto.drawPDFPage(pagina)
        guard let imagen = contexto.makeImage() else { throw ErrorImportacion.ilegible }
        return ImagenTarjeta(cgImage: imagen)
    }
}
#endif
