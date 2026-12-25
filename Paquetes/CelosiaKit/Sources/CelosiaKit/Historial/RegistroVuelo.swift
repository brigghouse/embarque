import Foundation

/// Lo único que el historial guarda de un vuelo.
///
/// **No tiene nombre, localizador, billete, viajero frecuente, texto del código ni imágenes**, y
/// no debe tenerlos nunca: así un historial filtrado o una copia de seguridad no reabre el problema
/// que la app resuelve. Hay una prueba que falla si aparece una propiedad nueva sin revisar.
public struct RegistroVuelo: Equatable, Hashable, Sendable, Identifiable, Codable {
    public var id: UUID
    public var creado: Date
    public var origen: String
    public var destino: String
    public var operadora: String
    public var vuelo: String
    /// Mediodía UTC del día de vuelo, si se pudo deducir.
    public var fecha: Date?
    public var anioDeducido: Bool
    public var cabina: String
    public var asiento: String?

    public init(
        id: UUID = UUID(), creado: Date = Date(), origen: String, destino: String, operadora: String,
        vuelo: String, fecha: Date? = nil, anioDeducido: Bool = false, cabina: String = "", asiento: String? = nil
    ) {
        self.id = id
        self.creado = creado
        self.origen = origen
        self.destino = destino
        self.operadora = operadora
        self.vuelo = vuelo
        self.fecha = fecha
        self.anioDeducido = anioDeducido
        self.cabina = cabina
        self.asiento = asiento
    }

    /// Copia de un tramo solo los datos no identificativos.
    public init(tramo: BCBPTramo, creado: Date = Date()) {
        self.init(
            creado: creado, origen: tramo.origen, destino: tramo.destino, operadora: tramo.operadora,
            vuelo: tramo.vuelo, fecha: tramo.fechaDeducida, anioDeducido: tramo.anioDeducido,
            cabina: tramo.cabina == " " ? "" : String(tramo.cabina), asiento: tramo.asiento
        )
    }

    /// Un registro por tramo de la tarjeta.
    public static func registros(de documento: BCBPDocumento, creado: Date = Date()) -> [RegistroVuelo] {
        documento.tramos.map { RegistroVuelo(tramo: $0, creado: creado) }
    }

    /// Nombres de las propiedades que se guardan. La prueba de privacidad las compara con esta lista.
    public static let propiedadesPermitidas: Set<String> = [
        "id", "creado", "origen", "destino", "operadora", "vuelo", "fecha", "anioDeducido", "cabina", "asiento"
    ]
}

/// Totales simples de la pantalla de historial.
public struct TotalesHistorial: Equatable, Sendable {
    public let vuelos: Int
    public let aeropuertos: Int

    public init(_ registros: [RegistroVuelo]) {
        vuelos = registros.count
        aeropuertos = Set(registros.flatMap { [$0.origen, $0.destino] }.filter { !$0.isEmpty }).count
    }
}
