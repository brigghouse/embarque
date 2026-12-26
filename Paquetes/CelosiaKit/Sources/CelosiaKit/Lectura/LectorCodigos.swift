#if canImport(Vision) && canImport(CoreGraphics) && canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO
import Vision

public protocol LectorCodigosProtocolo: Sendable {
    /// Síncrono y lento: llámalo fuera del hilo principal.
    func leer(_ imagen: ImagenTarjeta) -> [LecturaCodigo]
}

/// Lee con Vision los códigos PDF417, Aztec, QR, DataMatrix y de una dimensión.
///
/// En modo exhaustivo hace varias pasadas y junta lo que encuentra cada una: la imagen tal cual, con
/// margen, en negativo (tarjetas en modo oscuro), en espejo, girada 45° y a trozos ampliados (códigos
/// pequeños en una foto grande). Una sola pasada se conforma con el primer código y deja pasar el resto.
public struct LectorCodigos: LectorCodigosProtocolo {
    /// Con `false` hace solo la primera pasada.
    public var exhaustivo: Bool

    public init(exhaustivo: Bool = true) {
        self.exhaustivo = exhaustivo
    }

    public func leer(_ imagen: ImagenTarjeta) -> [LecturaCodigo] {
        leerConDetalle(imagen).lecturas
    }

    /// Como `leer`, y además dice qué pasadas aportaron algo y si Vision llegó a ejecutarse.
    /// `ejecutado` es `false` si falló cualquiera de las pasadas básicas: no se da por mirado lo que no se miró.
    public func leerConDetalle(
        _ imagen: ImagenTarjeta
    ) -> (lecturas: [LecturaCodigo], estrategia: String, ejecutado: Bool) {
        var halladas: [LecturaCodigo] = []
        var nombres: [String] = []
        func sumar(_ nuevas: [LecturaCodigo], _ nombre: String) {
            var aporta = false
            for nueva in nuevas {
                if let indice = halladas.firstIndex(where: { Self.esElMismo($0, nueva) }) {
                    // Dos pasadas ven el mismo código con cajas algo distintas: se guarda la que abarca las dos.
                    if halladas[indice].carga.isEmpty, !nueva.carga.isEmpty {
                        halladas[indice].carga = nueva.carga
                        halladas[indice].simbologia = nueva.simbologia
                        aporta = true
                    }
                    halladas[indice].esquinas = Self.esquinas(halladas[indice].caja.union(nueva.caja))
                } else {
                    halladas.append(nueva)
                    aporta = true
                }
            }
            if aporta { nombres.append(nombre) }
        }

        guard let directas = detectar(imagen.cgImage, revision: nil, vista: nil) else {
            return ([], "ninguna", false)
        }
        sumar(directas, "directa")
        guard exhaustivo else { return (halladas, nombres.first ?? "ninguna", true) }

        let predeterminada = VNDetectBarcodesRequest.defaultRevision
        for revision in VNDetectBarcodesRequest.supportedRevisions where revision != predeterminada {
            sumar(detectar(imagen.cgImage, revision: revision, vista: nil) ?? [], "revisión \(revision)")
        }
        var ejecutado = true
        for vista in Vista.todas(para: imagen) {
            autoreleasepool {
                guard let copia = vista.dibujar(imagen), let vistas = detectar(copia, revision: nil, vista: vista) else {
                    ejecutado = false
                    return
                }
                // Un código sin contenido en una copia retocada suele ser ruido; en la original, no.
                sumar(vistas.filter { !$0.carga.isEmpty }, vista.nombre)
            }
        }
        return (halladas, nombres.isEmpty ? "ninguna" : nombres.joined(separator: " + "), ejecutado)
    }

    private static func esElMismo(_ a: LecturaCodigo, _ b: LecturaCodigo) -> Bool {
        if !a.carga.isEmpty, !b.carga.isEmpty, a.carga != b.carga { return false }
        return Geometria.fraccion(de: a.caja, dentroDe: b.caja) > 0.5 || Geometria.fraccion(de: b.caja, dentroDe: a.caja) > 0.5
    }

    private static func esquinas(_ caja: CGRect) -> [CGPoint] {
        [CGPoint(x: caja.minX, y: caja.minY), CGPoint(x: caja.maxX, y: caja.minY),
         CGPoint(x: caja.maxX, y: caja.maxY), CGPoint(x: caja.minX, y: caja.maxY)]
    }

    private static let simbologias: [VNBarcodeSymbology: Simbologia] = [
        .pdf417: .pdf417, .microPDF417: .pdf417, .aztec: .aztec, .qr: .qr, .microQR: .qr, .dataMatrix: .dataMatrix,
        .code128: .lineal, .code39: .lineal, .code39Checksum: .lineal, .code39FullASCII: .lineal,
        .code39FullASCIIChecksum: .lineal, .code93: .lineal, .code93i: .lineal, .i2of5: .lineal,
        .i2of5Checksum: .lineal, .itf14: .lineal, .codabar: .lineal, .ean13: .lineal, .ean8: .lineal, .upce: .lineal
    ]

    /// `nil` si Vision no pudo ejecutarse.
    private func detectar(_ imagen: CGImage, revision: Int?, vista: Vista?) -> [LecturaCodigo]? {
        let peticion = VNDetectBarcodesRequest()
        if let revision { peticion.revision = revision }
        // Cada revisión conoce unas simbologías: pedir otra es un error.
        if let admitidas = try? peticion.supportedSymbologies() {
            peticion.symbologies = admitidas.filter { Self.simbologias[$0] != nil }
        } else {
            peticion.symbologies = [.pdf417, .aztec, .qr, .dataMatrix]
        }
        let manejador = VNImageRequestHandler(cgImage: imagen, orientation: .up, options: [:])
        do {
            try manejador.perform([peticion])
        } catch {
            return nil
        }
        let ancho = CGFloat(imagen.width), alto = CGFloat(imagen.height)
        return (peticion.results ?? []).compactMap { observacion in
            guard let simbologia = Self.simbologias[observacion.symbology] else { return nil }
            let carga = observacion.payloadStringValue ?? ""
            // Los códigos de una dimensión no llevan apenas control de errores: uno corto es casi siempre ruido.
            if simbologia == .lineal, carga.count < 6 { return nil }
            // Vision mide desde abajo a la izquierda; Celosía, desde arriba a la izquierda.
            let esquinas = [observacion.topLeft, observacion.topRight, observacion.bottomRight, observacion.bottomLeft].map {
                let punto = CGPoint(x: $0.x * ancho, y: (1 - $0.y) * alto)
                return vista?.enOriginal(punto) ?? CGPoint(x: min(max($0.x, 0), 1), y: min(max(1 - $0.y, 0), 1))
            }
            // Si el mismo código sale dos veces en la foto se devuelven los dos: hay que tapar ambos.
            return LecturaCodigo(carga: carga, simbologia: simbologia, esquinas: esquinas)
        }
    }
}

/// Una copia retocada de la imagen y cómo volver de sus coordenadas a las de la original.
private struct Vista {
    let nombre: String
    let ancho: Int
    let alto: Int
    /// De píxeles de la original a píxeles de la copia (origen arriba a la izquierda en las dos).
    let transformacion: CGAffineTransform
    let tamanoOriginal: CGSize
    var negativo = false

    func enOriginal(_ punto: CGPoint) -> CGPoint {
        let p = punto.applying(transformacion.inverted())
        return CGPoint(x: min(max(p.x / tamanoOriginal.width, 0), 1), y: min(max(p.y / tamanoOriginal.height, 0), 1))
    }

    func dibujar(_ imagen: ImagenTarjeta) -> CGImage? {
        guard let contexto = Lienzo.nuevo(ancho: ancho, alto: alto) else { return nil }
        contexto.interpolationQuality = .high
        contexto.translateBy(x: 0, y: CGFloat(alto))
        contexto.scaleBy(x: 1, y: -1)
        contexto.saveGState()
        contexto.concatenate(transformacion)
        contexto.translateBy(x: 0, y: tamanoOriginal.height)
        contexto.scaleBy(x: 1, y: -1)
        contexto.draw(imagen.cgImage, in: CGRect(origin: .zero, size: tamanoOriginal))
        contexto.restoreGState()
        if negativo {
            contexto.setBlendMode(.difference)
            contexto.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
            contexto.fill(CGRect(x: 0, y: 0, width: ancho, height: alto))
        }
        return contexto.makeImage()
    }

    static func todas(para imagen: ImagenTarjeta) -> [Vista] {
        let w = CGFloat(imagen.ancho), h = CGFloat(imagen.alto), mayor = max(w, h)
        let tamano = CGSize(width: w, height: h)
        // Las pequeñas se amplían al doble; las grandes no pasan de 2400 px de lado por la memoria.
        let escala = mayor < 1500 ? 2 : min(1, 2400 / mayor)
        let margen = max(32, (mayor * escala * 0.1).rounded())
        func con(_ nombre: String, espejo: Bool = false, negativo: Bool = false) -> Vista {
            let ancho = w * escala + 2 * margen, alto = h * escala + 2 * margen
            var t = CGAffineTransform(scaleX: escala, y: escala)
                .concatenating(CGAffineTransform(translationX: margen, y: margen))
            if espejo {
                t = t.concatenating(CGAffineTransform(scaleX: -1, y: 1)).concatenating(CGAffineTransform(translationX: ancho, y: 0))
            }
            return Vista(nombre: nombre, ancho: Int(ancho), alto: Int(alto), transformacion: t, tamanoOriginal: tamano, negativo: negativo)
        }
        let lado = (w + h) * escala / 2.0.squareRoot()
        let giro = CGAffineTransform(translationX: -w / 2, y: -h / 2)
            .concatenating(CGAffineTransform(scaleX: escala, y: escala))
            .concatenating(CGAffineTransform(rotationAngle: .pi / 4))
            .concatenating(CGAffineTransform(translationX: lado / 2, y: lado / 2))
        var vistas = [
            con("con margen"), con("negativo", negativo: true), con("espejo", espejo: true),
            Vista(nombre: "girada 45°", ancho: Int(lado), alto: Int(lado), transformacion: giro, tamanoOriginal: tamano)
        ]
        // Trozos de media imagen, solapados, ampliados.
        if mayor >= 1000 {
            let aumento = min(3, 2400 / (mayor / 2))
            for fila in 0...2 {
                for columna in 0...2 {
                    vistas.append(Vista(
                        nombre: "trozo", ancho: Int(w / 2 * aumento), alto: Int(h / 2 * aumento),
                        transformacion: CGAffineTransform(translationX: -w / 4 * CGFloat(columna), y: -h / 4 * CGFloat(fila))
                            .concatenating(CGAffineTransform(scaleX: aumento, y: aumento)),
                        tamanoOriginal: tamano
                    ))
                }
            }
        }
        return vistas
    }
}

/// Reconoce el texto impreso de una imagen, línea a línea y con la caja de cada palabra. Mira la imagen
/// en todos los sentidos: el resguardo de muchas tarjetas lleva el nombre en vertical.
public struct DetectorTexto: Sendable {
    public init() {}

    /// Síncrono y lento: llámalo fuera del hilo principal.
    /// - Returns: `nil` si el reconocimiento no pudo ejecutarse (no es lo mismo que «no hay texto»).
    public func detectar(_ imagen: ImagenTarjeta) -> [TextoReconocido]? {
        var todas: [TextoReconocido] = []
        for giro in GiroTexto.allCases {
            guard let lineas = autoreleasepool(invoking: { detectar(imagen, giro: giro) }) else { return nil }
            todas += lineas
        }
        return todas
    }

    private static func orientacion(_ giro: GiroTexto) -> CGImagePropertyOrientation {
        switch giro {
        case .derecho: .up
        case .haciaAbajo: .left
        case .haciaArriba: .right
        case .invertido: .down
        case .espejo: .upMirrored
        }
    }

    func detectar(_ imagen: ImagenTarjeta, giro: GiroTexto) -> [TextoReconocido]? {
        let peticion = VNRecognizeTextRequest()
        peticion.recognitionLevel = .accurate
        // Sin corrección de idioma: un localizador «K9QF3M» no es una palabra y no debe «arreglarse».
        peticion.usesLanguageCorrection = false
        let manejador = VNImageRequestHandler(cgImage: imagen.cgImage, orientation: Self.orientacion(giro), options: [:])
        do {
            try manejador.perform([peticion])
        } catch {
            return nil
        }
        guard let observaciones = peticion.results else { return nil }
        var lineas: [TextoReconocido] = []
        for observacion in observaciones {
            guard let candidato = observacion.topCandidates(1).first else { continue }
            let texto = candidato.string
            var palabras: [PalabraReconocida] = []
            var completas = true
            var inicio: String.Index?
            var indice = texto.startIndex
            while true {
                let esFinal = indice == texto.endIndex
                let dentro = !esFinal && (texto[indice].isLetter || texto[indice].isNumber)
                if dentro, inicio == nil {
                    inicio = indice
                } else if !dentro, let comienzo = inicio {
                    let rango = comienzo..<indice
                    if let rectangulo = try? candidato.boundingBox(for: rango) {
                        palabras.append(PalabraReconocida(
                            texto: String(texto[rango]), caja: giro.enOriginal(Self.voltear(rectangulo.boundingBox))
                        ))
                    } else {
                        completas = false
                    }
                    inicio = nil
                }
                if esFinal { break }
                indice = texto.index(after: indice)
            }
            lineas.append(TextoReconocido(
                texto: texto, caja: giro.enOriginal(Self.voltear(observacion.boundingBox)),
                palabras: completas ? palabras : [], giro: giro
            ))
        }
        return lineas
    }

    /// Vision mide desde abajo a la izquierda; Celosía, desde arriba a la izquierda.
    static func voltear(_ caja: CGRect) -> CGRect {
        CGRect(x: caja.minX, y: 1 - caja.maxY, width: caja.width, height: caja.height)
    }
}
#endif
