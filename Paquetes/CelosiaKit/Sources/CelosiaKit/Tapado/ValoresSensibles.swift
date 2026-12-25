#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Un valor del código que no debe quedar legible en el texto impreso.
public struct ValorSensible: Equatable, Hashable, Sendable {
    /// Ítem del que sale (11 nombre, 7 localizador, 143 billete, 236 viajero frecuente, 23 equipaje, 107 secuencia).
    public let item: Int
    /// Normalizado: mayúsculas, solo letras y cifras.
    public let texto: String
    /// `true` para valores cortos (2 o 3 caracteres, como un nombre «ANA»): solo cuentan si una
    /// palabra impresa es exactamente ese valor. Los demás cuentan también dentro de un texto más largo.
    public let soloPalabraEntera: Bool
}

/// Qué valores de una tarjeta hay que buscar en el texto impreso (PLAN 7, regla 4).
public enum ValoresSensibles {
    public static let longitudMinima = 4

    private static let tratamientos: Set<String> = [
        "MR", "MRS", "MS", "MISS", "MSTR", "MSS", "DR", "SR", "SRA", "SRTA", "CHD", "INF", "PROF"
    ]

    public static func de(_ documento: BCBPDocumento) -> [ValorSensible] {
        var valores: [ValorSensible] = []
        var vistos = Set<String>()
        func anadir(_ item: Int, _ texto: String?, cortoPermitido: Bool = false) {
            guard let texto else { return }
            let normalizado = normalizar(texto)
            let corto = normalizado.count < longitudMinima
            guard normalizado.count >= (cortoPermitido ? 2 : longitudMinima) else { return }
            guard vistos.insert("\(corto)|\(normalizado)").inserted else { return }
            valores.append(ValorSensible(item: item, texto: normalizado, soloPalabraEntera: corto))
        }

        for tramo in documento.tramos {
            anadir(7, tramo.localizador)
        }

        // Nombre: completo, por partes y en los dos órdenes.
        let apellido = documento.apellido ?? ""
        let pila = documento.nombrePila ?? ""
        let partesPila = partes(pila).filter { !tratamientos.contains($0) }
        anadir(11, apellido, cortoPermitido: true)
        for parte in partes(apellido) { anadir(11, parte, cortoPermitido: true) }
        for parte in partesPila { anadir(11, parte, cortoPermitido: true) }
        if !apellido.isEmpty, !partesPila.isEmpty {
            anadir(11, apellido + partesPila.joined())
            anadir(11, partesPila.joined() + apellido)
        }
        // El tratamiento (MR, MRS...) no se busca suelto, pero junto al nombre se tapa con él.
        let suelto = partes(pila).filter { tratamientos.contains($0) }.joined()
        if !suelto.isEmpty {
            let nombre = partesPila.joined()
            let apellidoPlano = normalizar(apellido)
            for combinacion in [nombre + suelto, suelto + nombre, apellidoPlano + nombre + suelto,
                                suelto + nombre + apellidoPlano, apellidoPlano + suelto, suelto + apellidoPlano]
            where combinacion != suelto {
                anadir(11, combinacion)
            }
        }
        if documento.apellido == nil { anadir(11, documento.nombre) }

        for tramo in documento.tramos {
            anadir(143, tramo.numeroDocumento)
            if let numero = tramo.numeroDocumento, let codigo = tramo.codigoNumericoAerolinea {
                anadir(143, codigo + numero)
            }
            anadir(236, tramo.viajeroFrecuente)
        }

        for item in [23, 31, 32] {
            guard let campo = documento.campo(item), campo.estado != .vacio else { continue }
            let etiqueta = String(String.UnicodeScalarView(campo.valorBruto.unicodeScalars.prefix(10)))
            anadir(item, etiqueta)
            // Los seis últimos dígitos de la etiqueta son el número que suele ir impreso.
            let escalares = Array(normalizar(etiqueta).unicodeScalars)
            if escalares.count == 10 {
                anadir(item, String(String.UnicodeScalarView(escalares[4...])))
            }
        }

        for tramo in documento.tramos {
            anadir(107, tramo.secuencia)
        }
        return valores
    }

    /// Mayúsculas, sin acentos y solo letras y cifras ASCII (sin espacios, guiones ni barras).
    public static func normalizar(_ texto: String) -> String {
        var salida = String.UnicodeScalarView()
        for escalar in texto.uppercased().unicodeScalars {
            if let plano = sinAcento[escalar] {
                salida.append(plano)
            } else if (48...57).contains(escalar.value) || (65...90).contains(escalar.value) {
                salida.append(escalar)
            }
        }
        return String(salida)
    }

    /// Como `normalizar`, pero además iguala los caracteres que un reconocedor de texto confunde
    /// (O y 0, I y 1...). Dos textos con el mismo esqueleto se consideran el mismo.
    public static func esqueleto(_ texto: String) -> [UInt8] {
        normalizar(texto).unicodeScalars.map { escalar in
            confundibles[escalar].map { UInt8($0.value) } ?? UInt8(escalar.value)
        }
    }

    /// Las partes de un nombre separadas por espacios, guiones o barras, ya normalizadas.
    static func partes(_ texto: String) -> [String] {
        texto.split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "/" || $0 == "." })
            .map { normalizar(String($0)) }
            .filter { !$0.isEmpty }
    }

    private static let sinAcento: [Unicode.Scalar: Unicode.Scalar] = [
        "Á": "A", "À": "A", "Â": "A", "Ä": "A", "Ã": "A", "É": "E", "È": "E", "Ê": "E", "Ë": "E",
        "Í": "I", "Ì": "I", "Î": "I", "Ï": "I", "Ó": "O", "Ò": "O", "Ô": "O", "Ö": "O", "Õ": "O",
        "Ú": "U", "Ù": "U", "Û": "U", "Ü": "U", "Ñ": "N", "Ç": "C"
    ]

    private static let confundibles: [Unicode.Scalar: Unicode.Scalar] = [
        "O": "0", "Q": "0", "D": "0", "I": "1", "L": "1", "Z": "2", "S": "5", "B": "8"
    ]
}

/// Dónde aparece un valor sensible dentro de una línea reconocida.
struct Coincidencia: Equatable {
    let valor: ValorSensible
    /// La caja de las palabras que lo contienen (sin ampliar).
    let caja: CGRect
}

enum BuscadorDeValores {
    /// Busca cada valor en la línea, palabra a palabra, tolerando separadores y confusiones del reconocedor.
    static func buscar(_ valores: [ValorSensible], en linea: TextoReconocido) -> [Coincidencia] {
        var palabras = linea.palabras.filter { !ValoresSensibles.normalizar($0.texto).isEmpty }
        if palabras.isEmpty {
            palabras = [PalabraReconocida(texto: linea.texto, caja: linea.caja)]
        }
        let esqueletos = palabras.map { ValoresSensibles.esqueleto($0.texto) }
        // Texto de la línea sin separadores y, para cada posición, a qué palabra pertenece.
        var corrido: [UInt8] = []
        var duenio: [Int] = []
        for (indice, esqueleto) in esqueletos.enumerated() {
            corrido.append(contentsOf: esqueleto)
            duenio.append(contentsOf: Array(repeating: indice, count: esqueleto.count))
        }

        var coincidencias: [Coincidencia] = []
        for valor in valores {
            let aguja = ValoresSensibles.esqueleto(valor.texto)
            guard !aguja.isEmpty else { continue }
            if valor.soloPalabraEntera {
                for (indice, esqueleto) in esqueletos.enumerated() where esqueleto == aguja {
                    coincidencias.append(Coincidencia(valor: valor, caja: palabras[indice].caja))
                }
                continue
            }
            guard corrido.count >= aguja.count else { continue }
            var inicio = 0
            while inicio + aguja.count <= corrido.count {
                if corrido[inicio..<(inicio + aguja.count)].elementsEqual(aguja) {
                    let primera = duenio[inicio], ultima = duenio[inicio + aguja.count - 1]
                    var caja = palabras[primera].caja
                    for indice in primera...ultima { caja = caja.union(palabras[indice].caja) }
                    coincidencias.append(Coincidencia(valor: valor, caja: caja))
                    inicio += aguja.count
                } else {
                    inicio += 1
                }
            }
        }
        return coincidencias
    }
}
