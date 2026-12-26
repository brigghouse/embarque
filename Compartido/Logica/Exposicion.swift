import CelosiaKit
import CoreGraphics
import Foundation

enum Exposicion {
    /// Los campos de riesgo alto con valor, sin repetir: el mismo valor en dos tramos cuenta una vez,
    /// igual que en `ResumenExposicion`.
    static func altos(_ documento: BCBPDocumento) -> [BCBPCampo] {
        var vistos = Set<String>()
        return documento.campos.filter { campo in
            campo.riesgo == .alto && campo.estado != .vacio && vistos.insert("\(campo.item)|\(campo.valorLimpio)").inserted
        }
    }

    /// Lo demás que cuenta la tarjeta (ruta, equipaje, firma...), agrupado y en una frase cada cosa.
    static func otros(_ documento: BCBPDocumento) -> [ResumenExposicion.Dato] {
        ResumenExposicion(documento).datos.filter { $0.riesgo != .alto }
    }

    /// Dónde se lee ese dato en la imagen: su texto impreso o, si no lo hemos visto, el código entero.
    static func sitio(de item: Int, zonas: [ZonaTapada], lectura: LecturaCodigo?) -> (rect: CGRect, impreso: Bool)? {
        // El número de billete se imprime entero, con el código de la aerolínea delante.
        let items = item == 142 || item == 143 ? [142, 143] : [item]
        let impresa = zonas.first { zona in items.contains { zona.origen == .texto(item: $0) } }
        if let impresa { return (impresa.rect, true) }
        return lectura.map { ($0.caja, false) }
    }
}

/// Qué se le dice a la persona tras releer la imagen final. «No se pudo comprobar» es un caso
/// propio: ni se parece a «limpio» ni deja compartir como si lo fuera.
enum Veredicto: Equatable, Sendable {
    case limpio
    /// No se lee ningún código, pero tampoco se leyó la tarjeta: puede haber uno borroso o cortado que
    /// otra app sí lea, y no se sabe qué textos son sensibles. No basta para darla por buena.
    case limpioSoloCodigos
    case quedaCodigo
    case quedaTexto(items: [Int])
    case sinComprobar
    case metadatos

    init(_ resultado: ResultadoVerificacion, hayDocumento: Bool) {
        if resultado.quedaCodigo {
            self = .quedaCodigo
        } else if !resultado.textos.isEmpty {
            var items: [Int] = []
            for texto in resultado.textos where !items.contains(texto.item) { items.append(texto.item) }
            self = .quedaTexto(items: items)
        } else if !resultado.codigoComprobado || !resultado.textoComprobado {
            self = .sinComprobar
        } else if !resultado.metadatos.isEmpty || !resultado.limpio {
            self = .metadatos
        } else {
            self = hayDocumento ? .limpio : .limpioSoloCodigos
        }
    }

    /// Solo entonces se puede compartir sin una confirmación expresa.
    var permiteCompartir: Bool { self == .limpio }

    /// Con un código legible no hay salida: quien lo lea tiene la tarjeta entera, y taparlo es un toque.
    var admiteConfirmacion: Bool { self != .quedaCodigo }
}
