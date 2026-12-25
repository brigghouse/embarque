#if canImport(Vision) && canImport(CoreGraphics) && canImport(ImageIO)
import CoreGraphics
import Foundation
import Vision

public protocol LectorCodigosProtocolo: Sendable {
    /// Síncrono y lento: llámalo fuera del hilo principal.
    func leer(_ imagen: ImagenTarjeta) -> [LecturaCodigo]
}

/// Lee con Vision los códigos PDF417, Aztec, QR y DataMatrix de una imagen.
///
/// Plan B incorporado (PLAN, T3): si la primera pasada no encuentra nada, prueba las demás
/// revisiones de la petición y, después, una copia con margen blanco y a doble tamaño.
public struct LectorCodigos: LectorCodigosProtocolo {
    /// Con `false` hace solo la primera pasada.
    public var exhaustivo: Bool

    public init(exhaustivo: Bool = true) {
        self.exhaustivo = exhaustivo
    }

    public func leer(_ imagen: ImagenTarjeta) -> [LecturaCodigo] {
        leerConDetalle(imagen).lecturas
    }

    /// Como `leer`, y además dice qué intento dio resultado y si Vision llegó a ejecutarse alguna vez.
    public func leerConDetalle(
        _ imagen: ImagenTarjeta
    ) -> (lecturas: [LecturaCodigo], estrategia: String, ejecutado: Bool) {
        let directo = Marco(escala: 1, margen: 0, ancho: CGFloat(imagen.ancho), alto: CGFloat(imagen.alto))
        let predeterminada = VNDetectBarcodesRequest.defaultRevision
        let otras = VNDetectBarcodesRequest.supportedRevisions.filter { $0 != predeterminada }.sorted(by: >)
        var ejecutado = false
        // Códigos que se ven pero no se dejan leer: solo se devuelven si ningún intento lee nada.
        var sinCarga: [LecturaCodigo] = []

        func intentar(_ cg: CGImage, _ marco: Marco, _ revisiones: [Int?]) -> (lecturas: [LecturaCodigo], revision: Int?)? {
            for revision in revisiones {
                guard let lecturas = detectar(cg, revision: revision, marco: marco) else { continue }
                ejecutado = true
                if lecturas.contains(where: { !$0.carga.isEmpty }) { return (lecturas, revision) }
                if sinCarga.isEmpty { sinCarga = lecturas }
            }
            return nil
        }
        func nombre(_ base: String, _ revision: Int?) -> String {
            revision.map { "\(base), revisión \($0)" } ?? base
        }

        let revisiones: [Int?] = exhaustivo ? [nil] + otras.map(Optional.some) : [nil]
        if let hallado = intentar(imagen.cgImage, directo, revisiones) {
            return (hallado.lecturas, nombre("directa", hallado.revision), true)
        }
        if exhaustivo, let (copia, marco) = conMargen(imagen), let hallado = intentar(copia, marco, revisiones) {
            return (hallado.lecturas, nombre("con margen ×\(Int(marco.escala))", hallado.revision), true)
        }
        return (sinCarga, sinCarga.isEmpty ? "ninguna" : "sin contenido legible", ejecutado)
    }

    /// Relación entre la imagen que ve Vision y la original.
    private struct Marco {
        let escala: CGFloat
        let margen: CGFloat
        let ancho: CGFloat
        let alto: CGFloat

        /// De un punto normalizado de Vision (origen abajo a la izquierda) a uno normalizado de la
        /// imagen original (origen arriba a la izquierda).
        func punto(_ vision: CGPoint) -> CGPoint {
            let anchoVisto = ancho * escala + 2 * margen
            let altoVisto = alto * escala + 2 * margen
            let x = (vision.x * anchoVisto - margen) / escala / ancho
            let y = ((1 - vision.y) * altoVisto - margen) / escala / alto
            return CGPoint(x: min(max(x, 0), 1), y: min(max(y, 0), 1))
        }
    }

    private func detectar(_ imagen: CGImage, revision: Int?, marco: Marco) -> [LecturaCodigo]? {
        let peticion = VNDetectBarcodesRequest()
        peticion.symbologies = [.pdf417, .aztec, .qr, .dataMatrix]
        if let revision { peticion.revision = revision }
        let manejador = VNImageRequestHandler(cgImage: imagen, orientation: .up, options: [:])
        do {
            try manejador.perform([peticion])
        } catch {
            return nil
        }
        var lecturas: [LecturaCodigo] = []
        for observacion in peticion.results ?? [] {
            guard let simbologia = Self.simbologia(observacion.symbology) else { continue }
            let carga = observacion.payloadStringValue ?? ""
            let esquinas = [observacion.topLeft, observacion.topRight, observacion.bottomRight, observacion.bottomLeft]
                .map(marco.punto)
            // Si el mismo código sale dos veces en la foto se devuelven los dos: hay que tapar ambos.
            lecturas.append(LecturaCodigo(carga: carga, simbologia: simbologia, esquinas: esquinas))
        }
        return lecturas
    }

    private static func simbologia(_ simbologia: VNBarcodeSymbology) -> Simbologia? {
        if simbologia == .pdf417 { return .pdf417 }
        if simbologia == .aztec { return .aztec }
        if simbologia == .qr { return .qr }
        if simbologia == .dataMatrix { return .dataMatrix }
        return nil
    }

    /// Copia con margen blanco alrededor; las imágenes pequeñas además se amplían al doble sin suavizar.
    private func conMargen(_ imagen: ImagenTarjeta) -> (CGImage, Marco)? {
        let ancho = CGFloat(imagen.ancho), alto = CGFloat(imagen.alto)
        let escala: CGFloat = max(ancho, alto) < 1500 ? 2 : 1
        let margen = max(32, (max(ancho, alto) * escala * 0.1).rounded())
        let anchoVisto = Int(ancho * escala + 2 * margen), altoVisto = Int(alto * escala + 2 * margen)
        guard max(anchoVisto, altoVisto) <= 8192,
              let contexto = Lienzo.nuevo(ancho: anchoVisto, alto: altoVisto) else { return nil }
        contexto.interpolationQuality = .none
        contexto.draw(imagen.cgImage, in: CGRect(x: margen, y: margen, width: ancho * escala, height: alto * escala))
        guard let copia = contexto.makeImage() else { return nil }
        return (copia, Marco(escala: escala, margen: margen, ancho: ancho, alto: alto))
    }
}

/// Reconoce el texto impreso de una imagen, línea a línea y con la caja de cada palabra.
public struct DetectorTexto: Sendable {
    public init() {}

    /// Síncrono y lento: llámalo fuera del hilo principal.
    /// - Returns: `nil` si el reconocimiento no pudo ejecutarse (no es lo mismo que «no hay texto»).
    public func detectar(_ imagen: ImagenTarjeta) -> [TextoReconocido]? {
        let peticion = VNRecognizeTextRequest()
        peticion.recognitionLevel = .accurate
        // Sin corrección de idioma: un localizador «K9QF3M» no es una palabra y no debe «arreglarse».
        peticion.usesLanguageCorrection = false
        let manejador = VNImageRequestHandler(cgImage: imagen.cgImage, orientation: .up, options: [:])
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
                            texto: String(texto[rango]), caja: Self.voltear(rectangulo.boundingBox)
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
                texto: texto, caja: Self.voltear(observacion.boundingBox), palabras: completas ? palabras : []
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
