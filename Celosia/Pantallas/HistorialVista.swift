import CelosiaKit
import SwiftUI

/// Vuelos guardados. Nunca enseña (ni tiene) nombre o localizador.
struct HistorialVista: View {
    @Environment(Historial.self) private var historial
    @State private var confirmando = false

    private struct Grupo: Identifiable {
        let id: Int
        let vuelos: [RegistroVuelo]
    }

    private var grupos: [Grupo] {
        Dictionary(grouping: historial.vuelos) { Formato.anio($0.fecha ?? $0.creado) }
            .sorted { $0.key > $1.key }
            .map { Grupo(id: $0.key, vuelos: $0.value) }
    }

    var body: some View {
        Group {
            if !historial.disponible {
                ContentUnavailableView(
                    Texto.t("historial.titulo"), systemImage: "exclamationmark.triangle",
                    description: Text(Texto.t("historial.error"))
                )
            } else if historial.vuelos.isEmpty {
                ContentUnavailableView(
                    Texto.t("historial.vacio.titulo"), systemImage: "bookmark",
                    description: Text(Texto.t("historial.vacio.cuerpo"))
                )
            } else {
                lista
            }
        }
        .navigationTitle(Texto.t("historial.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(Texto.t("historial.borrarTodo"), isPresented: $confirmando) {
            Button(Texto.t("comun.cancelar"), role: .cancel) {}
            Button(Texto.t("historial.borrarTodo"), role: .destructive) { historial.borrarTodo() }
        } message: {
            Text(Texto.t("historial.borrarTodo.confirmar", historial.vuelos.count))
        }
    }

    private var lista: some View {
        List {
            ForEach(grupos) { grupo in
                Section(String(grupo.id)) {
                    ForEach(grupo.vuelos) { vuelo in
                        fila(vuelo).swipeActions(edge: .trailing) {
                            Button(Texto.t("comun.borrar"), systemImage: "trash", role: .destructive) {
                                historial.borrar(vuelo.id)
                            }
                        }
                    }
                }
            }
            .headerProminence(.increased)
            Section {
                Button(Texto.t("historial.borrarTodo"), role: .destructive) { confirmando = true }
                    .accessibilityIdentifier(Identificadores.historialBorrarTodo)
            } footer: {
                Text(totales)
            }
        }
    }

    private var totales: String {
        let totales = historial.totales
        return Texto.t(totales.vuelos == 1 ? "historial.totales.uno" : "historial.totales", totales.vuelos, totales.aeropuertos)
    }

    private func fila(_ vuelo: RegistroVuelo) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(verbatim: vuelo.origen)
                Image(systemName: "airplane").font(.footnote).foregroundStyle(.tint)
                Text(verbatim: vuelo.destino)
            }
            .font(.headline)
            Text(Formato.resumen(vuelo)).font(.subheadline).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiqueta(vuelo))
        .accessibilityIdentifier("vuelo")
    }

    private func etiqueta(_ vuelo: RegistroVuelo) -> String {
        Texto.t(
            "resultado.ruta.a11y",
            Aeropuertos.ciudad(vuelo.origen) ?? Texto.deletreado(vuelo.origen),
            Aeropuertos.ciudad(vuelo.destino) ?? Texto.deletreado(vuelo.destino)
        ) + ", " + Formato.resumen(vuelo)
    }
}
