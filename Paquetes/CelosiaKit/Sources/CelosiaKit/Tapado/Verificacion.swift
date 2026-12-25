#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Lo que el verificador encontró al releer la imagen ya exportada.
public struct ResultadoVerificacion: Equatable, Sendable {
    public struct TextoLegible: Equatable, Sendable {
        /// Ítem del valor que sigue leyéndose.
        public let item: Int
        /// Dónde está, normalizado, origen arriba a la izquierda.
        public let caja: CGRect
    }

    /// Códigos que siguen siendo legibles (de cualquier tipo, sean o no una tarjeta).
    public var codigos: [LecturaCodigo]
    /// Valores sensibles que siguen leyéndose en el texto impreso.
    public var textos: [TextoLegible]
    /// Bloques de metadatos encontrados en el archivo (debe estar vacío).
    public var metadatos: [String]
    /// `false` si el reconocimiento de texto no pudo ejecutarse: entonces `textos` no dice nada.
    public var textoComprobado: Bool
    /// `false` si el lector de códigos no pudo ejecutarse: entonces `codigos` no dice nada.
    public var codigoComprobado: Bool

    public init(
        codigos: [LecturaCodigo] = [], textos: [TextoLegible] = [], metadatos: [String] = [],
        textoComprobado: Bool = true, codigoComprobado: Bool = true
    ) {
        self.codigos = codigos
        self.textos = textos
        self.metadatos = metadatos
        self.textoComprobado = textoComprobado
        self.codigoComprobado = codigoComprobado
    }

    /// Se comprobó todo y no queda ningún código legible, ni valor sensible, ni metadatos.
    /// Si alguna comprobación no pudo hacerse es `false`: no se da por bueno lo que no se ha mirado.
    public var limpio: Bool {
        codigoComprobado && textoComprobado && codigos.isEmpty && textos.isEmpty && metadatos.isEmpty
    }
    public var quedaCodigo: Bool { !codigos.isEmpty }

    /// Zonas que habría que tapar para que la verificación pase (para marcarlas en el editor).
    public var zonasPorTapar: [ZonaTapada] {
        codigos.map {
            ZonaTapada(rect: Geometria.ampliar($0.caja, fraccion: ProponedorZonas.margenCodigo), origen: .codigo)
        } + textos.map {
            ZonaTapada(rect: $0.caja, origen: .texto(item: $0.item))
        }
    }
}

/// La parte del verificador que no depende de Vision: decide con lo que se leyó en la imagen final.
public enum EvaluadorVerificacion {
    /// No recibe las zonas a propósito: algo legible cuenta aunque caiga dentro de una zona, porque
    /// eso querría decir que la zona no se pintó bien. La trama no necesita ninguna excepción.
    public static func evaluar(
        lecturas: [LecturaCodigo], textos: [TextoReconocido], documento: BCBPDocumento?,
        tamano: CGSize = CGSize(width: 1, height: 1),
        metadatos: [String] = [], textoComprobado: Bool = true, codigoComprobado: Bool = true
    ) -> ResultadoVerificacion {
        var legibles: [ResultadoVerificacion.TextoLegible] = []
        if let documento {
            let valores = ValoresSensibles.de(documento)
            for linea in textos {
                for coincidencia in BuscadorDeValores.buscar(valores, en: linea) {
                    let caja = ProponedorZonas.ampliarTexto(coincidencia.caja, tamano: tamano)
                    if !legibles.contains(where: { Geometria.fraccion(de: caja, dentroDe: $0.caja) > 0.5 }) {
                        legibles.append(.init(item: coincidencia.valor.item, caja: caja))
                    }
                }
            }
        }
        return ResultadoVerificacion(
            codigos: lecturas, textos: legibles, metadatos: metadatos,
            textoComprobado: textoComprobado, codigoComprobado: codigoComprobado
        )
    }
}
