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
            analisis = resultado
            fallo = resultado.problema.map { FalloLectura($0) }
        } catch let error as ErrorImportacion {
            fallo = FalloLectura(error)
        } catch {
            fallo = .ilegible
        }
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
        Group {
            if let fallo = lectura.fallo {
                ViewThatFits(in: .vertical) {
                    error(fallo)
                    ScrollView { error(fallo) }
                }
            } else {
                Cargando(texto: Texto.t("comun.cargando.leyendo"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Tema.Tinte.mostrador.ignoresSafeArea())
    }

    private func error(_ fallo: FalloLectura) -> some View {
        EstadoVacio(titulo: fallo.titulo, cuerpo: fallo.cuerpo) {
            VStack(spacing: Tema.Hueco.xs) {
                if let otra {
                    BotonPrincipal(titulo: Texto.t("error.elegirOtra"), accion: otra)
                }
                if let analisis = lectura.analisis {
                    if otra == nil {
                        BotonPrincipal(titulo: Texto.t("ext.taparAMano")) { tapar(analisis) }
                            .accessibilityIdentifier(Identificadores.falloTapar)
                    } else {
                        BotonSecundario(titulo: Texto.t("ext.taparAMano")) { tapar(analisis) }
                            .accessibilityIdentifier(Identificadores.falloTapar)
                    }
                }
                BotonTexto(titulo: Texto.t("comun.cerrar"), accion: cerrar)
                    .accessibilityIdentifier(Identificadores.cerrar)
            }
        }
    }
}
