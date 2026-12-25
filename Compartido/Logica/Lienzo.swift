import CelosiaKit
import CoreGraphics
import Foundation

/// Cuentas del lienzo del editor: de la imagen (0...1) a la pantalla y al revés. Sin SwiftUI, para probarlas.
struct GeometriaLienzo: Equatable, Sendable {
    static let ampliacionMaxima: CGFloat = 5
    /// Lado mínimo de una zona, en puntos de pantalla.
    static let ladoMinimo: CGFloat = 24

    var lienzo: CGSize
    /// Tamaño de la imagen en píxeles.
    var imagen: CGSize
    var ampliacion: CGFloat = 1
    var desplazamiento: CGSize = .zero
    var margen: CGFloat = 12

    /// Dónde cae la imagen dentro del lienzo.
    var marco: CGRect {
        let ancho = max(lienzo.width - 2 * margen, 1), alto = max(lienzo.height - 2 * margen, 1)
        let escala = min(ancho / max(imagen.width, 1), alto / max(imagen.height, 1)) * ampliacion
        let tamano = CGSize(width: imagen.width * escala, height: imagen.height * escala)
        return CGRect(
            x: (lienzo.width - tamano.width) / 2 + desplazamiento.width,
            y: (lienzo.height - tamano.height) / 2 + desplazamiento.height,
            width: tamano.width, height: tamano.height
        )
    }

    func enPantalla(_ rect: CGRect) -> CGRect {
        let marco = marco
        return CGRect(
            x: marco.minX + rect.minX * marco.width, y: marco.minY + rect.minY * marco.height,
            width: rect.width * marco.width, height: rect.height * marco.height
        )
    }

    func enImagen(_ punto: CGPoint) -> CGPoint {
        let marco = marco
        guard marco.width > 0, marco.height > 0 else { return .zero }
        return CGPoint(x: (punto.x - marco.minX) / marco.width, y: (punto.y - marco.minY) / marco.height)
    }

    /// Deja la imagen al alcance: no permite arrastrarla fuera del lienzo.
    func limitada() -> GeometriaLienzo {
        var copia = self
        copia.ampliacion = min(max(ampliacion, 1), Self.ampliacionMaxima)
        let marco = copia.marco
        let holguraX = max(0, (marco.width - lienzo.width) / 2 + margen)
        let holguraY = max(0, (marco.height - lienzo.height) / 2 + margen)
        copia.desplazamiento.width = min(max(copia.desplazamiento.width, -holguraX), holguraX)
        copia.desplazamiento.height = min(max(copia.desplazamiento.height, -holguraY), holguraY)
        return copia
    }

    /// Amplía manteniendo quieto el punto que está bajo los dedos.
    func ampliada(por factor: CGFloat, en ancla: CGPoint) -> GeometriaLienzo {
        let fijo = enImagen(ancla)
        var copia = self
        copia.ampliacion = min(max(ampliacion * factor, 1), Self.ampliacionMaxima)
        let marco = copia.marco
        copia.desplazamiento.width += ancla.x - (marco.minX + fijo.x * marco.width)
        copia.desplazamiento.height += ancla.y - (marco.minY + fijo.y * marco.height)
        return copia.limitada()
    }

    func centrada(en rect: CGRect) -> GeometriaLienzo {
        var copia = self
        let zona = enPantalla(rect)
        copia.desplazamiento.width += lienzo.width / 2 - zona.midX
        copia.desplazamiento.height += lienzo.height / 2 - zona.midY
        return copia.limitada()
    }

    /// Lado mínimo de una zona, en coordenadas de la imagen.
    var minimo: CGSize {
        let marco = marco
        return CGSize(width: min(1, Self.ladoMinimo / marco.width), height: min(1, Self.ladoMinimo / marco.height))
    }
}

enum Esquina: CaseIterable, Sendable {
    case arribaIzquierda, arribaDerecha, abajoIzquierda, abajoDerecha

    func punto(en rect: CGRect) -> CGPoint {
        switch self {
        case .arribaIzquierda: CGPoint(x: rect.minX, y: rect.minY)
        case .arribaDerecha: CGPoint(x: rect.maxX, y: rect.minY)
        case .abajoIzquierda: CGPoint(x: rect.minX, y: rect.maxY)
        case .abajoDerecha: CGPoint(x: rect.maxX, y: rect.maxY)
        }
    }

    var opuesta: Esquina {
        switch self {
        case .arribaIzquierda: .abajoDerecha
        case .arribaDerecha: .abajoIzquierda
        case .abajoIzquierda: .arribaDerecha
        case .abajoDerecha: .arribaIzquierda
        }
    }
}

/// Cambios de forma de una zona, siempre dentro de la imagen.
enum FormaZona {
    static func movida(_ rect: CGRect, dx: CGFloat, dy: CGFloat) -> CGRect {
        CGRect(
            x: min(max(rect.minX + dx, 0), 1 - rect.width), y: min(max(rect.minY + dy, 0), 1 - rect.height),
            width: rect.width, height: rect.height
        )
    }

    /// Rectángulo entre dos puntos, con un lado mínimo y sin salirse de la imagen.
    static func entre(_ a: CGPoint, _ b: CGPoint, minimo: CGSize) -> CGRect {
        func tramo(_ fijo: CGFloat, _ movil: CGFloat, _ minimo: CGFloat) -> (CGFloat, CGFloat) {
            let fijo = min(max(fijo, 0), 1)
            var otro = min(max(movil, 0), 1)
            if abs(otro - fijo) < minimo {
                otro = movil >= fijo ? fijo + minimo : fijo - minimo
                if otro > 1 { otro = fijo - minimo }
                if otro < 0 { otro = min(1, fijo + minimo) }
            }
            return (min(fijo, otro), max(fijo, otro))
        }
        let x = tramo(a.x, b.x, minimo.width), y = tramo(a.y, b.y, minimo.height)
        return CGRect(x: x.0, y: y.0, width: x.1 - x.0, height: y.1 - y.0)
    }

    static func redimensionada(_ rect: CGRect, esquina: Esquina, hasta punto: CGPoint, minimo: CGSize) -> CGRect {
        entre(esquina.opuesta.punto(en: rect), punto, minimo: minimo)
    }

    /// Crece (factor > 1) o mengua alrededor de su centro.
    static func escalada(_ rect: CGRect, por factor: CGFloat, minimo: CGSize) -> CGRect {
        let ancho = min(1, max(rect.width * factor, minimo.width)), alto = min(1, max(rect.height * factor, minimo.height))
        return movida(CGRect(x: rect.midX - ancho / 2, y: rect.midY - alto / 2, width: ancho, height: alto), dx: 0, dy: 0)
    }
}
