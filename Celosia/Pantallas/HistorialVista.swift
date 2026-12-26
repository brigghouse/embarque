import CelosiaKit
import SwiftUI

/// P8 · Historial local y opcional. Nunca enseña (ni tiene) nombre o localizador.
struct HistorialVista: View {
    @Environment(Historial.self) private var historial
    @Environment(\.dismiss) private var cerrar
    @ScaledMetric(relativeTo: .title) private var tamanoRuta: CGFloat = 28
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
        NavigationStack {
            Group {
                if !historial.disponible {
                    EstadoVacio(titulo: Texto.t("historial.titulo"), cuerpo: Texto.t("historial.error"))
                } else if historial.vuelos.isEmpty {
                    EstadoVacio(titulo: Texto.t("historial.vacio.titulo"), cuerpo: Texto.t("historial.vacio.cuerpo"))
                } else {
                    lista
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Texto.t("comun.cerrar")) { cerrar() }
                        .accessibilityIdentifier(Identificadores.cerrar)
                }
            }
            .pantallaCelosia()
        }
        .presentationDragIndicator(.visible)
        .alert(Texto.t("historial.borrarTodo"), isPresented: $confirmando) {
            Button(Texto.t("comun.cancelar"), role: .cancel) {}
            Button(Texto.t("historial.borrarTodo"), role: .destructive) { historial.borrarTodo() }
        } message: {
            Text(Texto.t("historial.borrarTodo.confirmar", historial.vuelos.count))
        }
    }

    private var lista: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Tema.Hueco.xxs) {
                    Text(Texto.t("historial.titulo"))
                        .font(Tema.Letra.titular)
                        .foregroundStyle(Tema.Tinte.tinta)
                        .accessibilityAddTraits(.isHeader)
                    Text(totales).font(Tema.Letra.nota).foregroundStyle(Tema.Tinte.tinta2)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: Tema.Hueco.m, bottom: 0, trailing: Tema.Hueco.m))
                .listRowSeparator(.hidden)
            }
            ForEach(grupos) { grupo in
                Section {
                    ForEach(grupo.vuelos) { vuelo in
                        fila(vuelo)
                            .listRowBackground(Tema.Tinte.papel)
                            .listRowSeparatorTint(Tema.Tinte.filete)
                            .swipeActions(edge: .trailing) {
                                Button(Texto.t("comun.borrar"), role: .destructive) { historial.borrar(vuelo.id) }
                                    .tint(Tema.Tinte.riesgoAlto)
                            }
                    }
                } header: {
                    Rotulo(String(grupo.id))
                }
            }
            Section {
                BotonTexto(titulo: Texto.t("historial.borrarTodo"), destructivo: true) { confirmando = true }
                    .accessibilityIdentifier(Identificadores.historialBorrarTodo)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: Tema.Hueco.m, bottom: 0, trailing: Tema.Hueco.m))
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private var totales: String {
        let totales = historial.totales
        return Texto.t(totales.vuelos == 1 ? "historial.totales.uno" : "historial.totales", totales.vuelos, totales.aeropuertos)
    }

    private func fila(_ vuelo: RegistroVuelo) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            RutaTexto(origen: vuelo.origen, destino: vuelo.destino, tamano: tamanoRuta)
            Text(Formato.resumen(vuelo)).font(Tema.Letra.bruto).foregroundStyle(Tema.Tinte.tinta2)
        }
        .frame(minHeight: 72 - 2 * Tema.Hueco.xs)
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
