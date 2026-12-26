import Foundation

/// Por qué no se pudo abrir un archivo.
public enum ErrorImportacion: Error, Equatable, Sendable {
    /// No es una imagen ni un PDF que se pueda leer.
    case ilegible
    /// El PDF pide contraseña.
    case pdfProtegido

    public var mensaje: TextoBilingue {
        switch self {
        case .ilegible:
            TextoBilingue(es: "No se puede leer esta imagen. Prueba con otra foto o con una captura de pantalla.",
                          en: "This image can't be read. Try another photo or a screenshot.")
        case .pdfProtegido:
            TextoBilingue(es: "Este PDF está protegido con contraseña. Ábrelo en otra app y comparte una captura.",
                          en: "This PDF is password-protected. Open it in another app and share a screenshot.")
        }
    }
}

/// Por qué lo leído no dio una tarjeta de embarque.
public enum ProblemaLectura: Error, Equatable, Sendable {
    /// No hay ningún código en la imagen (o el texto pegado está vacío).
    case sinCodigo
    /// Hay un código, pero no es una tarjeta de embarque (por ejemplo, un QR con una dirección web).
    case noEsTarjeta
    /// Parece una tarjeta de embarque, pero está dañada o incompleta.
    case codigoDanado(BCBPError)

    public var mensaje: TextoBilingue {
        switch self {
        case .sinCodigo:
            TextoBilingue(es: "No hemos encontrado ningún código en la imagen. Asegúrate de que el código se ve entero y enfocado.",
                          en: "We couldn't find any code in the image. Make sure the whole code is visible and in focus.")
        case .noEsTarjeta:
            TextoBilingue(es: "Hay un código, pero no es una tarjeta de embarque.",
                          en: "There is a code, but it isn't a boarding pass.")
        case .codigoDanado(let error):
            TextoBilingue(es: "El código parece de una tarjeta de embarque, pero está dañado o incompleto. " + error.mensaje.es,
                          en: "The code looks like a boarding pass, but it is damaged or incomplete. " + error.mensaje.en)
        }
    }
}

public extension BCBPError {
    /// La causa, en palabras del usuario (nunca el error técnico).
    var mensaje: TextoBilingue {
        switch self {
        case .vacio:
            TextoBilingue(es: "No hay texto.", en: "There is no text.")
        case .demasiadoCorto(let longitud):
            TextoBilingue(es: "Tiene \(longitud) caracteres y una tarjeta lleva al menos 60. Puede que se hayan perdido espacios al copiar.",
                          en: "It has \(longitud) characters and a pass carries at least 60. Spaces may have been lost when copying.")
        case .formatoNoM:
            TextoBilingue(es: "El código de una tarjeta de embarque empieza por «M».",
                          en: "A boarding pass code starts with “M”.")
        case .tramosInvalidos:
            TextoBilingue(es: "El número de vuelos tiene que ser de 1 a 4.", en: "The number of flights must be 1 to 4.")
        case .tamanoNoHexadecimal(let posicion):
            TextoBilingue(es: "En la posición \(posicion + 1) debería haber un tamaño y hay otra cosa.",
                          en: "Position \(posicion + 1) should hold a size, but holds something else.")
        case .demasiadoLargo:
            TextoBilingue(es: "Es demasiado texto para una tarjeta de embarque.",
                          en: "That is too much text for a boarding pass.")
        case .tamanoExcedeTexto(let posicion):
            TextoBilingue(es: "El tamaño de la posición \(posicion + 1) anuncia más datos de los que hay: el código está cortado.",
                          en: "The size at position \(posicion + 1) announces more data than there is: the code is cut off.")
        }
    }
}

public extension BCBPAviso {
    var mensaje: TextoBilingue {
        switch self {
        case .caracteresNoASCII:
            TextoBilingue(es: "El código contiene caracteres que el formato no admite.",
                          en: "The code contains characters the format doesn't allow.")
        case .minusculas:
            TextoBilingue(es: "El código lleva minúsculas; lo normal son mayúsculas.",
                          en: "The code has lowercase letters; uppercase is the norm.")
        case .campoParcial:
            TextoBilingue(es: "Un dato se corta a la mitad: la aerolínea acortó el bloque.",
                          en: "One field is cut in half: the airline shortened the block.")
        case .tamanoIncoherente:
            TextoBilingue(es: "Un tamaño interno no cuadra con el resto; se ha leído lo que cabe.",
                          en: "An inner size doesn't match the rest; what fits has been read.")
        case .sinMarcaDeVersion:
            TextoBilingue(es: "Los datos opcionales no siguen el formato habitual; se muestran en bruto.",
                          en: "The optional data doesn't follow the usual layout; it is shown raw.")
        case .datosDesconocidos:
            TextoBilingue(es: "Hay campos de una versión del formato más nueva; se muestran sin interpretar.",
                          en: "There are fields from a newer version of the format; they are shown uninterpreted.")
        case .diaJulianoInvalido:
            TextoBilingue(es: "La fecha de vuelo no es un día del año válido.",
                          en: "The flight date isn't a valid day of the year.")
        case .seguridadIncompleta:
            TextoBilingue(es: "El bloque de seguridad está incompleto.", en: "The security block is incomplete.")
        case .datosSobrantes:
            TextoBilingue(es: "Sobra texto después del final de la tarjeta.",
                          en: "There is extra text after the end of the pass.")
        }
    }
}

/// Decide qué se ha leído: una tarjeta, otra cosa o nada (PLAN, errores con texto propio).
public enum ClasificadorLectura {
    /// La primera carga que sea una tarjeta de embarque, con su posición en la lista.
    /// - Throws: `ProblemaLectura`.
    public static func tarjeta(
        entre cargas: [String], referencia: Date? = nil
    ) throws -> (indice: Int, documento: BCBPDocumento) {
        var danado: BCBPError?
        for (indice, carga) in cargas.enumerated() {
            do {
                let documento = try BCBPDecodificador.decodificar(carga)
                return (indice, referencia.map { BCBPFechas.completar(documento, referencia: $0) } ?? documento)
            } catch let error as BCBPError {
                if danado == nil, pareceTarjeta(carga) { danado = error }
            } catch {}
        }
        if cargas.isEmpty { throw ProblemaLectura.sinCodigo }
        if let danado { throw ProblemaLectura.codigoDanado(danado) }
        throw ProblemaLectura.noEsTarjeta
    }

    /// Para el texto pegado a mano.
    /// - Throws: `ProblemaLectura` (`.sinCodigo` si está en blanco).
    public static func tarjeta(texto: String, referencia: Date? = nil) throws -> BCBPDocumento {
        guard !texto.allSatisfy(\.isWhitespace) else { throw ProblemaLectura.sinCodigo }
        return try tarjeta(entre: [texto], referencia: referencia).documento
    }

    /// Empieza como una tarjeta: «M», un número de tramos y un nombre con barra o al menos 23 caracteres.
    static func pareceTarjeta(_ carga: String) -> Bool {
        let escalares = Array(carga.unicodeScalars)
        guard escalares.count >= 2, escalares[0] == "M" || escalares[0] == "m",
              (49...52).contains(escalares[1].value) else { return false }
        return escalares.count >= 23 || escalares.contains("/")
    }

    /// `true` si los datos son un PDF.
    public static func esPDF(_ datos: Data) -> Bool {
        datos.prefix(1024).range(of: Data("%PDF-".utf8)) != nil
    }
}
