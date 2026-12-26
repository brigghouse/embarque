import CelosiaKit
import Foundation

/// Cómo se enseña cada dato del código.
enum Formato {
    static func numeroDeVuelo(_ vuelo: String) -> String {
        vuelo.trimmingCharacters(in: .whitespaces)
    }

    /// «014C» → «14C». `nil` si no hay asiento.
    static func asiento(_ asiento: String) -> String? {
        let limpio = asiento.trimmingCharacters(in: .whitespaces)
        guard !limpio.isEmpty else { return nil }
        let sinCeros = String(limpio.drop { $0 == "0" })
        return sinCeros.isEmpty ? limpio : sinCeros
    }

    static func vuelo(operadora: String, numero: String) -> String {
        [operadora, numero].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func ruta(_ origen: String, _ destino: String) -> String { origen + " → " + destino }

    /// Nombre del campo («Localizador»), del catálogo del núcleo.
    static func nombre(item: Int) -> String {
        CatalogoCampos.ficha(item: item)?.nombre.texto() ?? Texto.t("campo.generico", item)
    }

    static func nombre(_ riesgo: BCBPRiesgo) -> String { Texto.t("riesgo.\(riesgo.rawValue)") }
    static func nombre(_ seccion: BCBPSeccion) -> String { Texto.t("grupo.\(seccion.rawValue)") }

    /// Valor para enseñar: sin relleno; `nil` si la aerolínea no lo rellenó.
    static func valor(_ campo: BCBPCampo) -> String? {
        guard campo.estado != .vacio, !campo.valorLimpio.isEmpty else { return nil }
        return campo.estado == .parcial ? campo.valorLimpio + "…" : campo.valorLimpio
    }

    // MARK: Fechas (el núcleo las da al mediodía UTC)

    static func fechaLarga(_ fecha: Date) -> String {
        var estilo = Date.FormatStyle.dateTime.day().month(.abbreviated).year()
        estilo.timeZone = BCBPFechas.calendario.timeZone
        return fecha.formatted(estilo.locale(Texto.region))
    }

    static func fechaCorta(_ fecha: Date) -> String {
        var estilo = Date.FormatStyle.dateTime.day().month(.abbreviated)
        estilo.timeZone = BCBPFechas.calendario.timeZone
        return fecha.formatted(estilo.locale(Texto.region))
    }

    static func anio(_ fecha: Date) -> Int { BCBPFechas.calendario.component(.year, from: fecha) }

    /// «XX 9041 · 14 feb · 14C · Y», para el historial.
    static func resumen(_ vuelo: RegistroVuelo) -> String {
        var partes = [Self.vuelo(operadora: vuelo.operadora, numero: vuelo.vuelo)]
        if let fecha = vuelo.fecha { partes.append(fechaCorta(fecha)) }
        if let asiento = vuelo.asiento.flatMap(asiento) { partes.append(asiento) }
        partes.append(vuelo.cabina)
        return partes.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// Ciudad de cada aeropuerto en el idioma de la app (OurAirports y Wikidata, sin derechos reservados).
/// Si no se sabe su nombre en ese idioma, se enseña solo el código.
enum Aeropuertos {
    private struct Ciudad: Decodable {
        let es: String?
        let en: String?
    }

    private static let ciudades: [String: Ciudad] = {
        guard let url = Bundle.main.url(forResource: "aeropuertos", withExtension: "json"),
              let datos = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: Ciudad].self, from: datos)) ?? [:]
    }()

    static func ciudad(_ codigo: String, idioma: String = Texto.idioma) -> String? {
        let ciudad = ciudades[codigo.trimmingCharacters(in: .whitespaces).uppercased()]
        return idioma == "es" ? ciudad?.es : ciudad?.en
    }
}

/// Preferencias en `UserDefaults`. Ninguna guarda datos de la tarjeta.
enum Ajustes {
    static let bienvenidaVista = "bienvenidaVista"
    static let guardarAutomatico = "guardarAutomatico"
    static let calidadExportacion = "calidadExportacion"

    static var calidad: CalidadExportacion {
        CalidadExportacion(rawValue: UserDefaults.standard.string(forKey: calidadExportacion) ?? "") ?? .alta
    }

    static func borrarTodo() {
        for clave in [bienvenidaVista, guardarAutomatico, calidadExportacion] {
            UserDefaults.standard.removeObject(forKey: clave)
        }
    }
}
