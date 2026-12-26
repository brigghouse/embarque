#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

public enum Simbologia: String, Sendable, CaseIterable, Codable {
    case pdf417, aztec, qr, dataMatrix
    /// Código de barras de una dimensión: etiquetas de equipaje, billetes, tarjetas de socio.
    case lineal
}

/// Un código leído en una imagen.
public struct LecturaCodigo: Equatable, Sendable {
    /// El texto del código. Vacío si se ve un código pero no se puede leer su contenido como texto.
    public var carga: String
    public var simbologia: Simbologia
    /// Las cuatro esquinas, normalizadas (0...1) con el origen arriba a la izquierda.
    public var esquinas: [CGPoint]

    public init(carga: String, simbologia: Simbologia, esquinas: [CGPoint]) {
        self.carga = carga
        self.simbologia = simbologia
        self.esquinas = esquinas
    }

    /// El rectángulo recto que contiene las esquinas.
    public var caja: CGRect { Geometria.envolvente(esquinas) }
}

/// Un trozo de una línea reconocida (una tira de letras y cifras) con su caja.
public struct PalabraReconocida: Equatable, Sendable {
    public var texto: String
    /// Normalizada, origen arriba a la izquierda.
    public var caja: CGRect

    public init(texto: String, caja: CGRect) {
        self.texto = texto
        self.caja = caja
    }
}

/// Una línea de texto reconocida en la imagen.
public struct TextoReconocido: Equatable, Sendable {
    public var texto: String
    /// Normalizada, origen arriba a la izquierda.
    public var caja: CGRect
    /// Vacío si el reconocedor no da cajas por palabra: entonces se usa la línea entera.
    public var palabras: [PalabraReconocida]
    /// Cómo hay que girar la imagen para leerla.
    public var giro: GiroTexto

    public init(texto: String, caja: CGRect, palabras: [PalabraReconocida] = [], giro: GiroTexto = .derecho) {
        self.giro = giro
        self.texto = texto
        self.caja = caja
        self.palabras = palabras
    }
}

/// Sentido en que está escrito un texto. Las cajas son siempre de la imagen sin girar.
public enum GiroTexto: Sendable, CaseIterable {
    case derecho, haciaAbajo, haciaArriba, invertido, espejo

    /// De la imagen girada a la imagen original (normalizado, origen arriba a la izquierda).
    func enOriginal(_ r: CGRect) -> CGRect {
        switch self {
        case .derecho: r
        // Se lee de arriba abajo: la imagen se giró a la izquierda para leerlo.
        case .haciaAbajo: CGRect(x: 1 - r.maxY, y: r.minX, width: r.height, height: r.width)
        case .haciaArriba: CGRect(x: r.minY, y: 1 - r.maxX, width: r.height, height: r.width)
        case .invertido: CGRect(x: 1 - r.maxX, y: 1 - r.maxY, width: r.width, height: r.height)
        case .espejo: CGRect(x: 1 - r.maxX, y: r.minY, width: r.width, height: r.height)
        }
    }

    /// De la imagen original a la girada: la inversa.
    func enGirada(_ r: CGRect) -> CGRect {
        switch self {
        case .derecho, .invertido, .espejo: enOriginal(r)
        case .haciaAbajo: GiroTexto.haciaArriba.enOriginal(r)
        case .haciaArriba: GiroTexto.haciaAbajo.enOriginal(r)
        }
    }
}

public extension [TextoReconocido] {
    /// `true` si la letra es tan pequeña que el reconocedor se salta líneas que una persona sí lee. Con ella,
    /// no encontrar un dato en la imagen final no demuestra nada. Se mira en la imagen **sin tapar**: en la
    /// tapada quedan sobre todo los rótulos, que siempre son pequeños.
    ///
    /// Se mide el ancho por letra: en fotos grandes Vision da cajas mucho más altas que la letra (41 px para 16).
    func letraPequena(en tamano: CGSize) -> Bool {
        let anchos = anchosDeLetra(en: tamano)
        // El cuarto superior: los valores van en letra mayor que sus rótulos, y son los que importan.
        return !anchos.isEmpty && anchos[anchos.count * 3 / 4] < 14
    }

    /// Píxeles por letra de cada línea, de menor a mayor.
    internal func anchosDeLetra(en tamano: CGSize) -> [CGFloat] {
        filter { $0.giro != .espejo && !$0.texto.isEmpty }.map { linea in
            let largo = linea.giro == .derecho || linea.giro == .invertido
                ? linea.caja.width * tamano.width : linea.caja.height * tamano.height
            return largo / CGFloat(linea.texto.count)
        }.sorted()
    }
}

/// Un rectángulo que se tapa en la versión publicable.
public struct ZonaTapada: Equatable, Sendable, Identifiable {
    public enum Origen: Equatable, Hashable, Sendable {
        /// El código de barras.
        case codigo
        /// Texto impreso que coincide con el valor de ese ítem del código.
        case texto(item: Int)
        /// La dibujó el usuario.
        case manual
    }

    public var id: UUID
    /// Normalizado (0...1) sobre la imagen, origen arriba a la izquierda.
    public var rect: CGRect
    public var origen: Origen
    /// Las zonas inactivas no se pintan: el usuario puede desactivar una propuesta.
    public var activa: Bool

    public init(id: UUID = UUID(), rect: CGRect, origen: Origen, activa: Bool = true) {
        self.id = id
        self.rect = rect
        self.origen = origen
        self.activa = activa
    }

    /// El rectángulo en píxeles de una imagen de ese tamaño, ajustado hacia fuera a píxeles enteros.
    public func rectEnPixeles(ancho: Int, alto: Int) -> CGRect {
        Geometria.enPixeles(rect, ancho: ancho, alto: alto)
    }
}

/// Formato del archivo exportado.
public enum FormatoExportacion: Equatable, Sendable {
    /// Calidad de 0 a 1.
    case jpeg(calidad: Double)
    case png

    public var extensionDeArchivo: String {
        switch self {
        case .jpeg: "jpg"
        case .png: "png"
        }
    }

    public var tipoUniforme: String {
        switch self {
        case .jpeg: "public.jpeg"
        case .png: "public.png"
        }
    }
}

/// Calidad de exportación que guarda Ajustes (`calidadExportacion`).
public enum CalidadExportacion: String, Sendable, CaseIterable, Codable {
    case alta, media, sinPerdida

    public var formato: FormatoExportacion {
        switch self {
        case .alta: .jpeg(calidad: 0.92)
        case .media: .jpeg(calidad: 0.8)
        case .sinPerdida: .png
        }
    }
}

enum Geometria {
    static let unidad = CGRect(x: 0, y: 0, width: 1, height: 1)

    static func envolvente(_ puntos: [CGPoint]) -> CGRect {
        guard let primero = puntos.first else { return .zero }
        var minX = primero.x, maxX = primero.x, minY = primero.y, maxY = primero.y
        for punto in puntos.dropFirst() {
            minX = min(minX, punto.x); maxX = max(maxX, punto.x)
            minY = min(minY, punto.y); maxY = max(maxY, punto.y)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Amplía una fracción del ancho y del alto por cada lado y recorta a la imagen.
    static func ampliar(_ rect: CGRect, fraccion: CGFloat) -> CGRect {
        recortar(rect.insetBy(dx: -rect.width * fraccion, dy: -rect.height * fraccion))
    }

    static func recortar(_ rect: CGRect) -> CGRect {
        let recortado = rect.standardized.intersection(unidad)
        return recortado.isNull ? .zero : recortado
    }

    static func area(_ rect: CGRect) -> CGFloat {
        rect.isNull || rect.isEmpty ? 0 : rect.width * rect.height
    }

    /// Fracción del área de `interior` que queda dentro de `exterior`.
    static func fraccion(de interior: CGRect, dentroDe exterior: CGRect) -> CGFloat {
        let total = area(interior)
        guard total > 0 else { return exterior.contains(interior.origin) ? 1 : 0 }
        return area(interior.intersection(exterior)) / total
    }

    static func enPixeles(_ rect: CGRect, ancho: Int, alto: Int) -> CGRect {
        let w = CGFloat(ancho), h = CGFloat(alto)
        let minX = max(0, (rect.minX * w).rounded(.down))
        let minY = max(0, (rect.minY * h).rounded(.down))
        let maxX = min(w, (rect.maxX * w).rounded(.up))
        let maxY = min(h, (rect.maxY * h).rounded(.up))
        return CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }
}
