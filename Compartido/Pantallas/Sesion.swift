import CelosiaKit
import CoreGraphics
import Foundation
import Observation

/// Una tarjeta leída: lo decodificado y, si vino de una foto o un PDF, su análisis (solo en memoria).
@MainActor
@Observable
final class SesionTarjeta: Identifiable, Hashable {
    nonisolated let id = UUID()
    let documento: BCBPDocumento
    let analisis: AnalisisTarjeta?
    var guardada = false

    init(documento: BCBPDocumento, analisis: AnalisisTarjeta? = nil) {
        self.documento = documento
        self.analisis = analisis
    }

    nonisolated static func == (a: SesionTarjeta, b: SesionTarjeta) -> Bool { a.id == b.id }
    nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Por qué no hay tarjeta, con título y cuerpo propios.
enum FalloLectura: Equatable, Sendable {
    case sinCodigo, noBCBP, danado, pdfProtegido, ilegible

    init(_ error: ErrorImportacion) {
        self = error == .pdfProtegido ? .pdfProtegido : .ilegible
    }

    init(_ problema: ProblemaLectura) {
        switch problema {
        case .sinCodigo: self = .sinCodigo
        case .noEsTarjeta: self = .noBCBP
        case .codigoDanado: self = .danado
        }
    }

    private var clave: String {
        switch self {
        case .sinCodigo: "sinCodigo"
        case .noBCBP: "noBCBP"
        case .danado: "danado"
        case .pdfProtegido: "pdfProtegido"
        case .ilegible: "ilegible"
        }
    }

    var icono: String {
        switch self {
        case .sinCodigo: "barcode.viewfinder"
        case .noBCBP: "qrcode"
        case .danado: "barcode"
        case .pdfProtegido: "lock.doc"
        case .ilegible: "exclamationmark.triangle"
        }
    }

    var titulo: String { Texto.t("error.\(clave).titulo") }
    var cuerpo: String { Texto.t("error.\(clave).cuerpo") }
}

/// Validación de P10, con el mensaje de `error.pegar.*`.
enum ValidacionPegado: Equatable {
    case vacio
    case valido(BCBPDocumento)
    case error(String)

    static func validar(_ texto: String, referencia: Date = Date()) -> ValidacionPegado {
        // Los espacios cuentan: solo se quitan los saltos de línea de los extremos.
        let limpio = texto.trimmingCharacters(in: .newlines)
        guard !limpio.allSatisfy(\.isWhitespace) else { return .vacio }
        do {
            let documento = try BCBPDecodificador.decodificar(limpio)
            return .valido(BCBPFechas.completar(documento, referencia: referencia))
        } catch let error as BCBPError {
            return .error(mensaje(error))
        } catch {
            return .error(Texto.t("error.pegar.tramos"))
        }
    }

    private static func mensaje(_ error: BCBPError) -> String {
        switch error {
        case .vacio: Texto.t("error.pegar.corto", 0)
        case .demasiadoCorto(let longitud): Texto.t("error.pegar.corto", longitud)
        case .formatoNoM(let caracter): Texto.t("error.pegar.formato", String(caracter))
        case .tramosInvalidos: Texto.t("error.pegar.tramos")
        case .demasiadoLargo: error.mensaje.texto()
        case .tamanoNoHexadecimal(let posicion), .tamanoExcedeTexto(let posicion): Texto.t("error.pegar.tamano", posicion + 1)
        }
    }
}
