import CelosiaKit
import Foundation
import UniformTypeIdentifiers

/// Saca los datos de lo que otra app comparte: la primera imagen o el primer PDF.
enum ExtractorCompartido {
    /// Tipo que se va a pedir: PDF antes que imagen (algunos proveedores dan las dos cosas).
    static func tipo(de proveedor: NSItemProvider) -> String? {
        for tipo in [UTType.pdf, UTType.image] where proveedor.hasItemConformingToTypeIdentifier(tipo.identifier) {
            // El tipo concreto (public.png) si lo hay: el genérico no siempre trae datos.
            return proveedor.registeredTypeIdentifiers.first { UTType($0)?.conforms(to: tipo) == true } ?? tipo.identifier
        }
        return nil
    }

    static func datos(de proveedores: [NSItemProvider]) async throws -> Data {
        for proveedor in proveedores {
            guard let tipo = tipo(de: proveedor) else { continue }
            if let datos = await cargar(proveedor, tipo) { return datos }
        }
        throw ErrorImportacion.ilegible
    }

    private static func cargar(_ proveedor: NSItemProvider, _ tipo: String) async -> Data? {
        await withCheckedContinuation { continuacion in
            _ = proveedor.loadDataRepresentation(forTypeIdentifier: tipo) { datos, _ in
                continuacion.resume(returning: datos)
            }
        }
    }
}
