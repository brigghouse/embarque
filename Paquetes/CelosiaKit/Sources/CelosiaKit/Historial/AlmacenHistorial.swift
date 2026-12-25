#if canImport(SwiftData)
import Foundation
import SwiftData

/// Un vuelo del historial, tal como se guarda. Tiene exactamente las propiedades de
/// `RegistroVuelo`: ninguna identifica al pasajero ni a la reserva.
@Model
public final class VueloGuardado {
    public var id: UUID = UUID()
    public var creado: Date = Date()
    public var origen: String = ""
    public var destino: String = ""
    public var operadora: String = ""
    public var vuelo: String = ""
    public var fecha: Date?
    public var anioDeducido: Bool = false
    public var cabina: String = ""
    public var asiento: String?

    public init(_ registro: RegistroVuelo) {
        self.id = registro.id
        self.creado = registro.creado
        self.origen = registro.origen
        self.destino = registro.destino
        self.operadora = registro.operadora
        self.vuelo = registro.vuelo
        self.fecha = registro.fecha
        self.anioDeducido = registro.anioDeducido
        self.cabina = registro.cabina
        self.asiento = registro.asiento
    }

    public var registro: RegistroVuelo {
        RegistroVuelo(
            id: id, creado: creado, origen: origen, destino: destino, operadora: operadora, vuelo: vuelo,
            fecha: fecha, anioDeducido: anioDeducido, cabina: cabina, asiento: asiento
        )
    }
}

/// Historial local de vuelos (SwiftData, en `Application Support/Historial`, sin iCloud).
@MainActor
public final class AlmacenHistorial {
    /// Para `.modelContainer(...)` si la interfaz quiere usar `@Query` con `VueloGuardado`.
    public let contenedor: ModelContainer

    /// - Parameter enMemoria: `true` en pruebas y vistas previas: no escribe en disco.
    public init(enMemoria: Bool = false) throws {
        let esquema = Schema([VueloGuardado.self])
        let configuracion: ModelConfiguration
        if enMemoria {
            configuracion = ModelConfiguration(schema: esquema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            let carpeta = try Self.carpeta()
            configuracion = ModelConfiguration(
                schema: esquema, url: carpeta.appendingPathComponent("historial.store"), cloudKitDatabase: .none
            )
        }
        contenedor = try ModelContainer(for: esquema, configurations: [configuracion])
    }

    private static func carpeta() throws -> URL {
        let gestor = FileManager.default
        let carpeta = try gestor.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("Historial", isDirectory: true)
        try gestor.createDirectory(at: carpeta, withIntermediateDirectories: true)
        #if os(iOS)
        // Los archivos creados dentro heredan la protección: ilegibles con el iPhone bloqueado.
        try? gestor.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: carpeta.path)
        #endif
        return carpeta
    }

    /// Guarda un registro por tramo de la tarjeta. Solo se guardan los datos de `RegistroVuelo`.
    @discardableResult
    public func guardar(_ documento: BCBPDocumento) throws -> [RegistroVuelo] {
        let registros = RegistroVuelo.registros(de: documento)
        try guardar(registros)
        return registros
    }

    public func guardar(_ registros: [RegistroVuelo]) throws {
        let contexto = contenedor.mainContext
        for registro in registros {
            contexto.insert(VueloGuardado(registro))
        }
        try contexto.save()
    }

    /// Del más reciente al más antiguo (por fecha de vuelo y, si falta, por fecha de guardado).
    public func todos() throws -> [RegistroVuelo] {
        try guardados().map(\.registro).sorted { ($0.fecha ?? $0.creado) > ($1.fecha ?? $1.creado) }
    }

    public func borrar(id: UUID) throws {
        let contexto = contenedor.mainContext
        for vuelo in try guardados() where vuelo.id == id {
            contexto.delete(vuelo)
        }
        try contexto.save()
    }

    public func borrarTodo() throws {
        let contexto = contenedor.mainContext
        for vuelo in try guardados() {
            contexto.delete(vuelo)
        }
        try contexto.save()
    }

    public func totales() throws -> TotalesHistorial {
        TotalesHistorial(try todos())
    }

    private func guardados() throws -> [VueloGuardado] {
        try contenedor.mainContext.fetch(FetchDescriptor<VueloGuardado>())
    }
}
#endif
