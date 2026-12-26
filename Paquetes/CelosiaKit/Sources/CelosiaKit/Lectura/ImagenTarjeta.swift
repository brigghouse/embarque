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

    /// Más píxeles que cualquier cámara de iPhone: una imagen así solo busca agotar la memoria.
    static let pixelesMaximos = 150_000_000

    /// Abre una imagen (JPEG, PNG, HEIC...) o la primera página de un PDF.
    /// - Parameter ladoMaximo: se reduce al descodificar, sin pasar por el tamaño completo si el formato lo permite.
    /// - Throws: `ErrorImportacion`.
    public init(datos: Data, ladoMaximo: Int = ImagenTarjeta.ladoMaximo) throws {
        if ClasificadorLectura.esPDF(datos) {
            self = try ImportadorPDF.pagina(1, de: datos, ladoMaximo: ladoMaximo)
            return
        }
        guard let fuente = CGImageSourceCreateWithData(datos as CFData, nil),
              CGImageSourceGetCount(fuente) > 0 else { throw ErrorImportacion.ilegible }
        let medidas = CGImageSourceCopyPropertiesAtIndex(fuente, 0, nil) as? [CFString: Any]
        if let ancho = medidas?[kCGImagePropertyPixelWidth] as? Int, let alto = medidas?[kCGImagePropertyPixelHeight] as? Int {
            guard ancho > 0, alto > 0, ancho <= Self.pixelesMaximos / alto else { throw ErrorImportacion.ilegible }
        }
        // La miniatura «siempre» aplica la orientación y limita el tamaño; no arrastra metadatos.
        let opciones: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: ladoMaximo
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

/// Convierte una página de un PDF en imagen, a 300 ppp (sin pasar de `ImagenTarjeta.ladoMaximo`).
public enum ImportadorPDF {
    /// Cuántas páginas tiene; 0 si no se puede abrir.
    public static func paginas(_ datos: Data) -> Int {
        CGDataProvider(data: datos as CFData).flatMap(CGPDFDocument.init)?.numberOfPages ?? 0
    }

    /// - Parameter numero: la primera es la 1.
    /// - Throws: `ErrorImportacion`.
    public static func pagina(
        _ numero: Int, de datos: Data, puntosPorPulgada: CGFloat = 300, ladoMaximo: Int = ImagenTarjeta.ladoMaximo
    ) throws -> ImagenTarjeta {
        guard let proveedor = CGDataProvider(data: datos as CFData),
              let documento = CGPDFDocument(proveedor) else { throw ErrorImportacion.ilegible }
        if documento.isEncrypted, !documento.isUnlocked, !documento.unlockWithPassword("") {
            throw ErrorImportacion.pdfProtegido
        }
        guard numero >= 1, documento.numberOfPages >= numero, let pagina = documento.page(at: numero) else {
            throw ErrorImportacion.ilegible
        }
        let caja = pagina.getBoxRect(.cropBox)
        let girada = abs(Int(pagina.rotationAngle)) % 180 == 90
        let anchoPuntos = girada ? caja.height : caja.width
        let altoPuntos = girada ? caja.width : caja.height
        guard anchoPuntos > 1, altoPuntos > 1 else { throw ErrorImportacion.ilegible }
        let escala = min(puntosPorPulgada / 72, CGFloat(ladoMaximo) / max(anchoPuntos, altoPuntos))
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
