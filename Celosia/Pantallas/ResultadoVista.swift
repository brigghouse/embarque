import CelosiaKit
import SwiftUI

/// Qué lleva la tarjeta, con lo grave primero, y el paso a taparla.
struct ResultadoVista: View {
    let sesion: SesionTarjeta

    @Environment(Historial.self) private var historial
    @AppStorage(Ajustes.guardarAutomatico) private var guardarAutomatico = false
    @State private var trabajo: TrabajoTapado?
    @State private var falloAlGuardar = false

    var body: some View {
        List {
            ResumenTarjeta(documento: sesion.documento, analisis: sesion.analisis)
        }
        .modifier(BotonTapar(analisis: sesion.analisis, trabajo: $trabajo))
        .navigationTitle(Texto.t("resultado.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(
                    Texto.t(sesion.guardada ? "resultado.guardado" : "resultado.guardar"),
                    systemImage: sesion.guardada ? "bookmark.fill" : "bookmark", action: guardar
                )
                .disabled(sesion.guardada)
                .accessibilityIdentifier(Identificadores.resultadoGuardar)
            }
        }
        .navigationDestination(item: $trabajo) { EditorVista(trabajo: $0) }
        .alert(Texto.t("historial.error"), isPresented: $falloAlGuardar) {}
        .onAppear {
            if guardarAutomatico { guardar() }
        }
    }

    private func guardar() {
        guard !sesion.guardada else { return }
        guard historial.guardar(sesion.documento) else {
            falloAlGuardar = true
            return
        }
        sesion.guardada = true
        AccessibilityNotification.Announcement(Texto.t("resultado.guardado")).post()
    }
}
