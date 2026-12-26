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
    /// Cómo se compara con lo impreso.
    public let modo: Modo

    public enum Modo: Hashable, Sendable {
        /// Basta con que aparezca dentro de un texto más largo.
        case dentro
        /// Valores cortos (2 o 3 caracteres, como un nombre «ANA»): una palabra impresa es justo ese valor.
        case palabraEntera
        /// Al revés: una palabra impresa es el principio o el final del valor. Las aerolíneas pegan
        /// los nombres («LOPEZGARCIA») y el papel los separa, a veces en dos líneas.
        case trozo
        /// Una palabra impresa empieza por el valor: el código corta el nombre a 20 caracteres.
        case comienzo
    }

    public var soloPalabraEntera: Bool { modo == .palabraEntera }

    init(item: Int, texto: String, modo: Modo) {
        self.item = item
        self.texto = texto
        self.modo = modo
    }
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
            valores.append(ValorSensible(item: item, texto: normalizado, modo: corto ? .palabraEntera : .dentro))
            // «MUELLER» en el código es «MÜLLER» en el papel.
            if item == 11 {
                let sinDiptongos = normalizado.replacingOccurrences(of: "AE", with: "A")
                    .replacingOccurrences(of: "OE", with: "O").replacingOccurrences(of: "UE", with: "U")
                if sinDiptongos != normalizado, sinDiptongos.count >= longitudMinima,
                   vistos.insert("false|\(sinDiptongos)").inserted {
                    valores.append(ValorSensible(item: item, texto: sinDiptongos, modo: .dentro))
                }
            }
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
        // Nombres pegados: cada parte, sin el tratamiento que la aerolínea le haya añadido («JOHNMR»).
        for parte in partes(apellido) + partesPila {
            let sinTratamiento = quitarTratamientoPegado(parte)
            if sinTratamiento != parte { anadir(11, sinTratamiento, cortoPermitido: true) }
            if sinTratamiento.count > longitudMinima {
                valores.append(ValorSensible(item: 11, texto: sinTratamiento, modo: .trozo))
            }
        }
        // El campo mide 20: si viene lleno, la última parte puede estar cortada.
        if let campo = documento.campo(11), campo.estado == .completo, !campo.valorBruto.hasSuffix(" "),
           let ultima = partes(campo.valorBruto).last, ultima.count >= 3 {
            valores.append(ValorSensible(item: 11, texto: ultima, modo: .comienzo))
        }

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

    static func quitarTratamientoPegado(_ parte: String) -> String {
        for sufijo in ["MSTR", "MISS", "MRS", "MR", "MS"] where parte.hasSuffix(sufijo) {
            let resto = String(parte.dropLast(sufijo.count))
            return resto.count >= 3 ? resto : parte
        }
        return parte
    }

    /// Mayúsculas, sin acentos y solo letras y cifras ASCII (sin espacios, guiones ni barras).
    public static func normalizar(_ texto: String) -> String {
        var salida = String.UnicodeScalarView()
        // Al descomponer, la tilde queda como un carácter aparte y se descarta: vale para cualquier idioma.
        for escalar in texto.uppercased().decomposedStringWithCanonicalMapping.unicodeScalars {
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

    /// Letras latinas que no se descomponen en letra y tilde.
    private static let sinAcento: [Unicode.Scalar: Unicode.Scalar] = [
        "Ł": "L", "Ø": "O", "Đ": "D", "Ð": "D", "Ħ": "H", "Ŧ": "T", "İ": "I"
    ]

    private static let confundibles: [Unicode.Scalar: Unicode.Scalar] = [
        "O": "0", "Q": "0", "D": "0", "I": "1", "L": "1", "Z": "2", "S": "5", "B": "8", "G": "6"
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
            if valor.modo != .dentro {
                for (indice, esqueleto) in esqueletos.enumerated() where encaja(esqueleto, aguja, valor.modo) {
                    coincidencias.append(Coincidencia(valor: valor, caja: palabras[indice].caja))
                }
                continue
            }
            // Una persona sigue leyendo un localizador aunque el reconocedor falle en un carácter.
            // Con letra pequeña falla en dos («WSXHOP» por «W3XH8P»). En un número solo se admite uno: hay
            // menos cifras que letras y dos números distintos se parecerían demasiado.
            let conLetras = valor.item == 7 && valor.texto.utf8.contains { (65...90).contains($0) }
            let fallos = aguja.count >= 10 || (aguja.count >= 6 && conLetras) ? 2 : (aguja.count >= 6 ? 1 : 0)
            guard corrido.count >= aguja.count else { continue }
            var inicio = 0
            while inicio + aguja.count <= corrido.count {
                if seParecen(corrido[inicio..<(inicio + aguja.count)], aguja, fallos: fallos) {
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

    private static func encaja(_ palabra: [UInt8], _ valor: [UInt8], _ modo: ValorSensible.Modo) -> Bool {
        switch modo {
        case .dentro, .palabraEntera: palabra == valor
        case .trozo:
            palabra.count >= ValoresSensibles.longitudMinima && palabra.count < valor.count
                && (valor.starts(with: palabra) || valor.reversed().starts(with: palabra.reversed()))
        case .comienzo: palabra.starts(with: valor)
        }
    }

    private static func seParecen(_ trozo: ArraySlice<UInt8>, _ aguja: [UInt8], fallos: Int) -> Bool {
        var distintos = 0
        for (a, b) in zip(trozo, aguja) where a != b {
            distintos += 1
            if distintos > fallos { return false }
        }
        return true
    }
}
