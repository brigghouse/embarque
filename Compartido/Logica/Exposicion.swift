import CelosiaKit
import Foundation

/// Un rombo del medidor: un dato distinto de riesgo alto o medio.
struct MarcaExposicion: Identifiable, Equatable, Sendable {
    let id: Int
    let alto: Bool
    var tapado = false
}

enum Exposicion {
    /// Datos que la app no busca en el texto impreso (ruta, vuelo, fecha y comercializadora): aunque
    /// se tape el código, pueden seguir a la vista en el papel. Nunca se marcan como tapados.
    static let itemsSinBuscar: Set<Int> = [19, 26, 38, 42, 43, 46]

    /// Un elemento por dato distinto con valor (el mismo valor en dos tramos cuenta una vez, igual
    /// que `ResumenExposicion`). Primero los de riesgo alto.
    /// - Parameter verificacion: resultado de releer la imagen final; sin él nada cuenta como tapado.
    static func marcas(_ documento: BCBPDocumento, verificacion: ResultadoVerificacion? = nil) -> [MarcaExposicion] {
        var vistos = Set<String>()
        var altos: [Bool] = []
        var medios: [Bool] = []
        for campo in documento.campos where campo.estado != .vacio {
            guard campo.riesgo == .alto || campo.riesgo == .medio,
                  vistos.insert("\(campo.item)|\(campo.valorLimpio)").inserted else { continue }
            let tapado = verificacion.map { estaTapado(item: campo.item, $0) } ?? false
            if campo.riesgo == .alto { altos.append(tapado) } else { medios.append(tapado) }
        }
        return altos.enumerated().map { MarcaExposicion(id: $0.offset, alto: true, tapado: $0.element) }
            + medios.enumerated().map { MarcaExposicion(id: altos.count + $0.offset, alto: false, tapado: $0.element) }
    }

    /// Solo se da por tapado lo que se ha comprobado: sin código legible y sin ese texto a la vista.
    static func estaTapado(item: Int, _ resultado: ResultadoVerificacion) -> Bool {
        resultado.codigoComprobado && resultado.textoComprobado && !resultado.quedaCodigo
            && !itemsSinBuscar.contains(item) && !resultado.textos.contains { $0.item == item }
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
