import CelosiaKit
import Foundation
import Observation
import SwiftUI

/// Una lectura en curso: abre los datos, los analiza y guarda el resultado o el fallo.
@MainActor
@Observable
final class Lectura {
    private(set) var analisis: AnalisisTarjeta?
    private(set) var fallo: FalloLectura?

    /// - Parameter ladoMaximo: reduce antes la imagen (la extensión tiene poca memoria).
    func analizar(ladoMaximo: Int? = nil, _ datos: @escaping @Sendable () async throws -> Data?) async {
        do {
            guard let contenido = try await datos() else { throw ErrorImportacion.ilegible }
            let resultado = try await Task.detached(priority: .userInitiated) {
                try Analizador.analizarAhora(datos: contenido, ladoMaximo: ladoMaximo ?? ImagenTarjeta.ladoMaximo)
            }.value
            terminar(resultado)
        } catch let error as ErrorImportacion {
            fallo = FalloLectura(error)
        } catch {
            fallo = .ilegible
        }
    }

    /// Lo mismo con un fotograma de la cámara, que ya está en memoria.
    func analizar(_ imagen: ImagenTarjeta) async {
        terminar(await Task.detached(priority: .userInitiated) { Analizador.analizar(imagen) }.value)
    }

    private func terminar(_ resultado: AnalisisTarjeta) {
        analisis = resultado
        fallo = resultado.problema.map { FalloLectura($0) }
    }
}

/// Hoja que acompaña la lectura: cargando y, si no hay tarjeta, el motivo y qué se puede hacer.
struct LecturaVista: View {
    let lectura: Lectura
    /// `nil` en la extensión: allí no se puede elegir otra imagen.
    var otra: (() -> Void)?
    let tapar: (AnalisisTarjeta) -> Void
    let cerrar: () -> Void

    var body: some View {
        if let fallo = lectura.fallo {
            ContentUnavailableView {
                Label(fallo.titulo, systemImage: fallo.icono).accessibilityIdentifier(Identificadores.falloTitulo)
            } description: {
                Text(fallo.cuerpo).fixedSize(horizontal: false, vertical: true)
            } actions: {
                if let otra {
                    Button(Texto.t("error.elegirOtra"), action: otra).botonPrincipal()
                }
                if let analisis = lectura.analisis {
                    Button(Texto.t("ext.taparAMano")) { tapar(analisis) }
                        .botonSecundario()
                        .accessibilityIdentifier(Identificadores.falloTapar)
                }
                if otra != nil {
                    Button(Texto.t("comun.cerrar"), action: cerrar)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier(Identificadores.cerrar)
                }
            }
        } else {
            ProgressView(Texto.t("comun.cargando.leyendo"))
                .controlSize(.large)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
