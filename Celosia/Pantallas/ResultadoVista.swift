import CelosiaKit
import SwiftUI

/// P4 · Resultado: qué lleva la tarjeta, campo a campo.
struct ResultadoVista: View {
    let sesion: SesionTarjeta

    @Environment(Historial.self) private var historial
    @AppStorage(Ajustes.guardarAutomatico) private var guardarAutomatico = false
    @Environment(\.dynamicTypeSize) private var tamano
    @State private var tramoElegido = 0
    @State private var detalle: BCBPCampo?
    @State private var brutoVisible = false
    @State private var trabajo: TrabajoTapado?
    @State private var falloAlGuardar = false

    private var documento: BCBPDocumento { sesion.documento }

    private var tramo: BCBPTramo? {
        documento.tramos.indices.contains(tramoElegido) ? documento.tramos[tramoElegido] : documento.tramos.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let tramo {
                    CabeceraTarjeta(tramo: tramo)
                        .padding(.horizontal, Tema.Hueco.l)
                }
                if documento.tramos.count > 1 {
                    ChipTramo(
                        titulos: documento.tramos.map { "\($0.indice) · \($0.origen)–\($0.destino)" },
                        seleccion: $tramoElegido
                    )
                    .padding(.top, Tema.Hueco.s)
                }
                VStack(alignment: .leading, spacing: 0) {
                    AvisoParcial(documento: documento)
                    Resguardo { MedidorExposicion(marcas: Exposicion.marcas(documento)) }
                        .padding(.top, Tema.Hueco.m)
                    ForEach(BCBPSeccion.allCases, id: \.self) { seccion in
                        GrupoCampos(
                            seccion: seccion,
                            campos: GrupoCampos.campos(de: documento, seccion: seccion, tramo: tramo?.indice)
                        ) { detalle = $0 }
                    }
                    BotonTexto(titulo: Texto.t(brutoVisible ? "resultado.bruto.ocultar" : "resultado.bruto.ver")) {
                        withAnimation(Tema.Movimiento.normal) { brutoVisible.toggle() }
                    }
                    .padding(.top, Tema.Hueco.xl)
                    .accessibilityIdentifier(Identificadores.resultadoBruto)
                    if brutoVisible {
                        TextoBruto(texto: documento.textoBruto)
                    }
                    if tamano.isAccessibilitySize {
                        botonGuardar.padding(.top, Tema.Hueco.m)
                    }
                }
                .padding(.horizontal, Tema.Hueco.l)
            }
            .padding(.top, Tema.Hueco.xs)
            .padding(.bottom, Tema.Hueco.xxl)
            .anchoDeContenido()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { zonaInferior }
        .navigationTitle(Texto.t("resultado.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        .pantallaCelosia()
        .sheet(item: $detalle) { campo in
            DetalleCampoVista(campo: campo, documento: documento)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .navigationDestination(item: $trabajo) { trabajo in
            EditorVista(trabajo: trabajo)
        }
        .onAppear {
            if guardarAutomatico { guardar() }
        }
    }

    private var zonaInferior: some View {
        ZonaInferior {
            if falloAlGuardar {
                Aviso(tipo: .error, texto: Texto.t("historial.error"))
            }
            if let analisis = sesion.analisis {
                BotonPrincipal(titulo: Texto.t("resultado.publicable")) { trabajo = TrabajoTapado(analisis) }
                    .accessibilityIdentifier(Identificadores.resultadoPublicable)
            } else {
                Aviso(tipo: .informacion, texto: Texto.t("resultado.publicable.sinImagen"))
            }
            // Con letra muy grande, dos botones fijos se comerían media pantalla.
            if !tamano.isAccessibilitySize { botonGuardar }
        }
    }

    private var botonGuardar: some View {
        BotonSecundario(
            titulo: Texto.t(sesion.guardada ? "resultado.guardado" : "resultado.guardar"),
            icono: sesion.guardada ? "checkmark" : nil
        ) { guardar() }
        .disabled(sesion.guardada)
        .accessibilityIdentifier(Identificadores.resultadoGuardar)
    }

    private func guardar() {
        guard !sesion.guardada else { return }
        falloAlGuardar = !historial.guardar(documento)
        guard !falloAlGuardar else { return }
        sesion.guardada = true
        AccessibilityNotification.Announcement(Texto.t("resultado.guardado")).post()
    }
}
