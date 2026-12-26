#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Un dato sensible impreso y su sitio.
struct TextoSensible: Equatable {
    let item: Int
    let caja: CGRect
}

/// Une las dos búsquedas: los valores que lleva el código y lo que delata un rótulo impreso.
enum BuscadorDeTextos {
    static func buscar(_ textos: [TextoReconocido], documento: BCBPDocumento?) -> [TextoSensible] {
        let valores = documento.map(ValoresSensibles.de) ?? []
        // Al revés, «27 OCT» se lee «TOO 15»: la secuencia, de cuatro cifras, ahí solo da falsos avisos.
        let valoresEnEspejo = valores.filter { $0.item != 107 }
        return textos.flatMap { linea in
            BuscadorDeValores.buscar(linea.giro == .espejo ? valoresEnEspejo : valores, en: linea).map { TextoSensible(item: $0.valor.item, caja: $0.caja) }
        } + PatronesSensibles.buscar(textos)
    }
}

/// Datos sensibles que están en el papel y no en el código: el localizador de otra aerolínea en un
/// vuelo compartido, el número de billete o de viajero que la emisora no codificó, otro pasajero.
///
/// Se reconocen por su rótulo («LOCALIZADOR», «PNR», «ETKT»...) en la misma línea o justo encima, o
/// por su forma (los 13 dígitos de un billete). Es una ayuda, no una garantía.
enum PatronesSensibles {
    static let rotulos: [Int: Set<String>] = [
        7: ["LOCALIZADOR", "PNR", "RESERVA", "BOOKING", "LOCATOR", "RECLOC", "CONFIRMATION", "CONFIRMACION",
            "RESERVATION", "REFERENCIA", "REFERENCE", "REF"],
        11: ["NOMBRE", "NAME", "PASAJERO", "PASSENGER", "PAX", "APELLIDO", "APELLIDOS", "SURNAME"],
        23: ["BAG", "BAGS", "BAGGAGE", "EQUIPAJE", "MALETA", "BAGTAG", "TAG", "ETIQUETA"],
        143: ["ETKT", "TKT", "ETK", "BILLETE", "TICKET", "ETICKET"],
        236: ["FF", "FFP", "FQTV", "FREQUENT", "FLYER", "FRECUENTE", "SOCIO", "MEMBER", "MEMBERSHIP", "LOYALTY", "MILES"]
    ]

    /// Palabras corrientes de una tarjeta: nunca son un nombre ni un localizador.
    private static let corrientes: Set<String> = Set(rotulos.values.joined()).union([
        "ASIENTO", "SEAT", "PUERTA", "GATE", "VUELO", "FLIGHT", "FECHA", "DATE", "HORA", "TIME", "SALIDA",
        "DEPARTURE", "LLEGADA", "ARRIVAL", "EMBARQUE", "BOARDING", "PASS", "TARJETA", "CLASE", "CLASS", "CABINA",
        "CABIN", "GRUPO", "GROUP", "ZONE", "ZONA", "TERMINAL", "DESDE", "FROM", "HASTA", "TO", "DESTINO", "ORIGEN",
        "DESTINATION", "ORIGIN", "SEQ", "SEC", "SECUENCIA", "SEQUENCE", "NUMBER", "NUMERO", "NO", "NUM", "CODE",
        "CODIGO", "OF", "DE", "DEL", "LA", "EL", "THE", "Y", "AND", "OPERATED", "OPERADO", "BY", "POR", "STATUS",
        "ESTADO", "ECONOMY", "TURISTA", "BUSINESS", "PRIORITY", "PRIORIDAD", "CLOSES", "CIERRA", "MUESTRA", "SAMPLE",
        "CHECK", "ONLINE", "MOBILE", "INFO", "HAND", "CARRY", "FULL", "FREE", "ONLY", "SOLO", "TRAMO", "LEG",
        "AEROPUERTO", "AIRPORT", "DATOS", "DETAILS", "DETALLES", "GRACIAS", "THANKS", "WALLET", "FAST", "TRACK"
    ])
    private static let tratamientos: Set<String> = ["MR", "MRS", "MS", "MISS", "MSTR"]

    static func buscar(_ textos: [TextoReconocido]) -> [TextoSensible] {
        // «Debajo del rótulo» depende de cómo esté girado el texto: cada sentido, en su marco.
        GiroTexto.allCases.flatMap { giro in
            buscarDerechas(textos.filter { $0.giro == giro }.map { linea in
                TextoReconocido(
                    texto: linea.texto, caja: giro.enGirada(linea.caja),
                    palabras: linea.palabras.map { PalabraReconocida(texto: $0.texto, caja: giro.enGirada($0.caja)) })
            }).map { TextoSensible(item: $0.item, caja: giro.enOriginal($0.caja)) }
        }
    }

    private static func buscarDerechas(_ textos: [TextoReconocido]) -> [TextoSensible] {
        let lineas = textos.map(palabras)
        var hallados: [TextoSensible] = []
        for (indice, linea) in lineas.enumerated() {
            hallados += billetes(linea)
            hallados += nombresConTratamiento(linea)
            for (posicion, palabra) in linea.enumerated() {
                for (item, claves) in rotulos where claves.contains(palabra.plano) {
                    if let caja = valor(item, en: linea[(posicion + 1)...]) {
                        hallados.append(TextoSensible(item: item, caja: caja))
                    } else if let debajo = lineaDebajo(de: palabra.caja, entre: lineas, salvo: indice),
                              let caja = valor(item, en: debajo[...]) {
                        hallados.append(TextoSensible(item: item, caja: caja))
                    }
                }
            }
        }
        return hallados
    }

    // MARK: Forma de cada valor

    private struct Palabra {
        let bruto: String
        let plano: String
        let caja: CGRect
        var cifras: Int { plano.utf8.filter { (48...57).contains($0) }.count }
        var esNumero: Bool { !plano.isEmpty && cifras == plano.utf8.count }
    }

    private static func palabras(_ linea: TextoReconocido) -> [Palabra] {
        let origen = linea.palabras.isEmpty
            // Sin caja por palabra se parte el texto y todas heredan la de la línea.
            ? linea.texto.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
                .map { PalabraReconocida(texto: String($0), caja: linea.caja) }
            : linea.palabras
        return origen.map { Palabra(bruto: $0.texto, plano: ValoresSensibles.normalizar($0.texto), caja: $0.caja) }
            .filter { !$0.plano.isEmpty }
    }

    /// La caja del primer valor con la forma de ese dato, o `nil`.
    private static func valor(_ item: Int, en linea: ArraySlice<Palabra>) -> CGRect? {
        switch item {
        case 7:
            return linea.first {
                $0.plano.utf8.count == 6 && !$0.esNumero && $0.bruto == $0.bruto.uppercased()
                    && !corrientes.contains($0.plano)
            }?.caja
        case 11:
            var caja: CGRect?
            for palabra in linea {
                guard palabra.cifras == 0, !corrientes.contains(palabra.plano) else {
                    // «NOMBRE DEL PASAJERO: ...»: los rótulos del principio se saltan.
                    if caja == nil, corrientes.contains(palabra.plano) { continue }
                    break
                }
                caja = caja?.union(palabra.caja) ?? palabra.caja
            }
            return caja
        default:
            return numero(en: linea, minimo: item == 143 ? 10 : 6)
        }
    }

    /// Un número de al menos `minimo` cifras, aunque vaya partido en grupos («999 2400000017»).
    private static func numero(en linea: ArraySlice<Palabra>, minimo: Int) -> CGRect? {
        var cifras = 0
        var caja: CGRect?
        for palabra in linea {
            if palabra.esNumero || palabra.cifras >= 5 {
                cifras += palabra.cifras
                caja = caja?.union(palabra.caja) ?? palabra.caja
                if cifras >= minimo, !palabra.esNumero { return caja }
            } else if cifras >= minimo {
                return caja
            } else {
                cifras = 0
                caja = nil
            }
        }
        return cifras >= minimo ? caja : nil
    }

    /// Billete sin rótulo: 13 cifras seguidas, o 3 y 10.
    private static func billetes(_ linea: [Palabra]) -> [TextoSensible] {
        linea.indices.compactMap { indice in
            let palabra = linea[indice]
            guard palabra.esNumero else { return nil }
            if (13...14).contains(palabra.cifras) { return TextoSensible(item: 143, caja: palabra.caja) }
            guard palabra.cifras == 3, indice + 1 < linea.count, linea[indice + 1].esNumero,
                  (10...11).contains(linea[indice + 1].cifras) else { return nil }
            return TextoSensible(item: 143, caja: palabra.caja.union(linea[indice + 1].caja))
        }
    }

    /// «PEREZ/LUIS MR»: dos o más palabras en mayúsculas que terminan en un tratamiento.
    private static func nombresConTratamiento(_ linea: [Palabra]) -> [TextoSensible] {
        linea.indices.compactMap { indice in
            guard indice >= 2, tratamientos.contains(linea[indice].bruto) else { return nil }
            var caja = linea[indice].caja
            var partes = 0
            for palabra in linea[..<indice].reversed() {
                guard palabra.cifras == 0, palabra.plano.utf8.count >= 2, !corrientes.contains(palabra.plano) else { break }
                caja = caja.union(palabra.caja)
                partes += 1
            }
            return partes >= 2 ? TextoSensible(item: 11, caja: caja) : nil
        }
    }

    /// La línea pegada por debajo a un rótulo. La distancia es corta a propósito: si el valor está
    /// tapado, la línea siguiente ya queda demasiado lejos y no se confunde con él.
    private static func lineaDebajo(de rotulo: CGRect, entre lineas: [[Palabra]], salvo: Int) -> [Palabra]? {
        var mejor: (hueco: CGFloat, palabras: [Palabra])?
        for (indice, linea) in lineas.enumerated() where indice != salvo {
            let cercanas = linea.filter { $0.caja.maxX > rotulo.minX - rotulo.height }
            guard let primera = cercanas.first else { continue }
            let hueco = primera.caja.minY - rotulo.maxY
            // El doble del rótulo como mucho: con los aeropuertos en letra enorme justo debajo, un nombre
            // ya tapado se confundía con ellos.
            let alto = min(max(rotulo.height, primera.caja.height), 2 * rotulo.height)
            guard hueco > -0.3 * alto, hueco < 0.9 * alto, primera.caja.minX < rotulo.maxX + rotulo.height else { continue }
            if mejor == nil || hueco < mejor!.hueco { mejor = (hueco, cercanas) }
        }
        return mejor?.palabras
    }
}
