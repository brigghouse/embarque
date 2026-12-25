import CelosiaKit
import Foundation
import Observation

/// El historial que ven las pantallas. Envuelve `AlmacenHistorial`: si el almacén no se puede abrir,
/// la app sigue funcionando y lo dice, en vez de cerrarse o de fingir que ha guardado.
@MainActor
@Observable
final class Historial {
    private(set) var vuelos: [RegistroVuelo] = []
    let disponible: Bool
    @ObservationIgnored private let almacen: AlmacenHistorial?

    init(enMemoria: Bool = false) {
        almacen = try? AlmacenHistorial(enMemoria: enMemoria)
        disponible = almacen != nil
        recargar()
    }

    var totales: TotalesHistorial { TotalesHistorial(vuelos) }

    func guardar(_ documento: BCBPDocumento) -> Bool {
        intentar { try $0.guardar(documento) }
    }

    @discardableResult
    func borrar(_ id: UUID) -> Bool { intentar { try $0.borrar(id: id) } }

    @discardableResult
    func borrarTodo() -> Bool { intentar { try $0.borrarTodo() } }

    private func intentar(_ accion: (AlmacenHistorial) throws -> Void) -> Bool {
        guard let almacen else { return false }
        do {
            try accion(almacen)
            recargar()
            return true
        } catch {
            return false
        }
    }

    private func recargar() { vuelos = (try? almacen?.todos()) ?? [] }
}
