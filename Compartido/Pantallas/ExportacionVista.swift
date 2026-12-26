import CelosiaKit
import Photos
import SwiftUI

/// Una publicación ya hecha (imagen tapada, archivo y verificación), para navegar a P7.
final class PublicacionLista: Identifiable, Hashable, Sendable {
    let id = UUID()
    let publicacion: Publicacion

    init(_ publicacion: Publicacion) { self.publicacion = publicacion }

    static func == (a: PublicacionLista, b: PublicacionLista) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum GuardadoEnFotos {
    enum Resultado: Sendable { case guardada, sinPermiso, fallo }

    /// Añade el archivo tal cual (sin recodificar). Solo pide permiso para añadir, nunca para leer.
    nonisolated static func guardar(_ datos: Data) async -> Resultado {
        let permiso = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard permiso == .authorized || permiso == .limited else { return .sinPermiso }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: datos, options: nil)
            }
            return .guardada
        } catch {
            return .fallo
        }
    }
}

/// P7 · Resultado de releer la imagen final, y compartir o guardar.
struct ExportacionVista: View {
    let lista: PublicacionLista
    let trabajo: TrabajoTapado
    var alTerminar: (() -> Void)?

    @Environment(\.dismiss) private var volver
    @Environment(\.openURL) private var abrir
    @State private var verificacion: ResultadoVerificacion
    /// La persona ha aceptado exportar una imagen que no ha pasado la comprobación.
    @State private var aceptada = false
    @State private var preguntando = false
    @State private var repitiendo = false
    @State private var archivo: URL?
    @State private var guardado: GuardadoEnFotos.Resultado?
    @State private var guardando = false
    @State private var falloArchivo = false
    /// Último veredicto anunciado: su cambio dispara la vibración.
    @State private var anunciado: Veredicto?

    init(lista: PublicacionLista, trabajo: TrabajoTapado, alTerminar: (() -> Void)? = nil) {
        self.lista = lista
        self.trabajo = trabajo
        self.alTerminar = alTerminar
        _verificacion = State(initialValue: Lanzamiento.comprobacionFallida
            ? ResultadoVerificacion(textoComprobado: false, codigoComprobado: false)
            : lista.publicacion.verificacion)
    }

    private var veredicto: Veredicto { Veredicto(verificacion, hayDocumento: trabajo.documento != nil) }
    private static let enExtension = Bundle.main.bundlePath.hasSuffix(".appex")

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tema.Hueco.m) {
                resguardo
                VistaPrevia(imagen: lista.publicacion.imagen, marcas: verificacion.zonasPorTapar)
                Aviso(tipo: .informacion, texto: Texto.t("export.aviso"))
            }
            .padding(.horizontal, Tema.Hueco.l)
            .padding(.top, Tema.Hueco.xs)
            .padding(.bottom, Tema.Hueco.xxl)
            .anchoDeContenido()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { zonaInferior }
        .navigationTitle(Texto.t("editor.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let alTerminar {
                ToolbarItem(placement: .primaryAction) {
                    Button(Texto.t("comun.hecho"), action: alTerminar)
                }
            }
        }
        .pantallaCelosia()
        .sensoryFeedback(trigger: anunciado) { _, nuevo in
            nuevo.map { $0.permiteCompartir ? .success : .warning }
        }
        .onAppear {
            prepararArchivo()
            anunciado = veredicto
            AccessibilityNotification.Announcement(textos.titulo).post()
        }
        .onDisappear {
            archivo = nil
            Publicador.borrarTemporales()
        }
        .alert(Texto.t("export.exportarIgual"), isPresented: $preguntando) {
            Button(Texto.t("comun.cancelar"), role: .cancel) {}
            Button(Texto.t("export.exportarIgual"), role: .destructive) {
                aceptada = true
                prepararArchivo()
            }
        } message: {
            Text(Texto.t(textoConfirmar))
        }
    }

    // MARK: Veredicto

    /// El lector funcionó, pero con esa letra no encontrar nada no prueba nada: repetirlo no sirve.
    private var soloLetraPequena: Bool { trabajo.letraPequena && verificacion.codigoComprobado }

    private var textoConfirmar: String {
        switch veredicto {
        case .sinComprobar: "export.sinComprobar.confirmar"
        case .limpioSoloCodigos: "export.soloCodigos.confirmar"
        default: "export.exportarIgual.confirmar"
        }
    }

    private var textos: (titulo: String, cuerpo: String?) {
        switch veredicto {
        case .limpio: (Texto.t("export.limpio"), Texto.t("export.limpio.cuerpo"))
        case .limpioSoloCodigos: (Texto.t("export.soloCodigos"), Texto.t("export.soloCodigos.cuerpo"))
        case .quedaCodigo: (Texto.t("export.quedaCodigo"), nil)
        case .quedaTexto(let items):
            (Texto.t("export.quedaTexto", items.map(Formato.nombre(item:)).formatted(.list(type: .and).locale(Texto.region))), nil)
        case .sinComprobar:
            (Texto.t("export.sinComprobar"), Texto.t(soloLetraPequena ? "export.letraPequena.cuerpo" : "export.sinComprobar.cuerpo"))
        case .metadatos: (Texto.t("export.metadatos"), Texto.t("export.metadatos.cuerpo"))
        }
    }

    private var icono: (nombre: String, color: Color) {
        switch veredicto {
        case .limpio: ("checkmark.circle.fill", Tema.Tinte.persiana)
        case .quedaCodigo, .quedaTexto: ("exclamationmark.triangle.fill", Tema.Tinte.riesgoAlto)
        case .sinComprobar, .metadatos, .limpioSoloCodigos: ("questionmark.diamond.fill", Tema.Tinte.riesgoMedio)
        }
    }

    @ViewBuilder private var resguardo: some View {
        if let documento = trabajo.documento {
            let marcas = Exposicion.marcas(documento, verificacion: verificacion)
            ResguardoPartido {
                cabecera
            } matriz: {
                VStack(alignment: .leading, spacing: Tema.Hueco.s) {
                    MedidorExposicion(marcas: marcas)
                    if marcas.contains(where: \.tapado) {
                        Text(Texto.t("export.leyenda")).font(Tema.Letra.pie).foregroundStyle(Estilo.tinta3)
                    }
                }
                .padding(Tema.Hueco.m)
            }
        } else {
            Resguardo(relleno: 0) { cabecera }
        }
    }

    private var cabecera: some View {
        HStack(alignment: .top, spacing: Tema.Hueco.s) {
            Image(systemName: icono.nombre)
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(icono.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tema.Hueco.xxs) {
                Text(textos.titulo)
                    .font(Tema.Letra.titulo)
                    .foregroundStyle(Tema.Tinte.tinta)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(Identificadores.exportVeredicto)
                if let cuerpo = textos.cuerpo {
                    Text(cuerpo).font(Tema.Letra.nota).foregroundStyle(Tema.Tinte.tinta2)
                }
            }
        }
        .padding(Tema.Hueco.m)
    }

    // MARK: Botones

    private var zonaInferior: some View {
        ZonaInferior {
            if falloArchivo || guardado == .fallo {
                Aviso(tipo: .error, texto: Texto.t(falloArchivo ? "export.errorArchivo" : "export.errorGuardar"))
            } else if guardado == .sinPermiso {
                Aviso(
                    tipo: .error, texto: Texto.t("export.sinPermisoFotos"),
                    tituloAccion: Self.enExtension ? nil : Texto.t("comun.ajustesSistema")
                ) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { abrir(url) }
                }
            }
            if sePuedeCompartir {
                compartir
            } else if (veredicto == .sinComprobar && !soloLetraPequena) || veredicto == .metadatos {
                BotonPrincipal(
                    titulo: Texto.t(repitiendo ? "comun.cargando.comprobando" : "export.repetir"), cargando: repitiendo
                ) { repetir() }
                .accessibilityIdentifier(Identificadores.exportRepetir)
                exportarIgual
            } else {
                BotonPrincipal(titulo: Texto.t("export.volver")) {
                    trabajo.taparPendientes(verificacion.zonasPorTapar)
                    volver()
                }
                .accessibilityIdentifier(Identificadores.exportVolver)
                if veredicto.admiteConfirmacion { exportarIgual }
            }
        }
    }

    private var sePuedeCompartir: Bool {
        veredicto.permiteCompartir || (aceptada && veredicto.admiteConfirmacion)
    }

    private var exportarIgual: some View {
        BotonTexto(titulo: Texto.t("export.exportarIgual"), destructivo: true) { preguntando = true }
            .accessibilityIdentifier(Identificadores.exportIgual)
    }

    @ViewBuilder private var compartir: some View {
        if let archivo {
            ShareLink(item: archivo) {
                EtiquetaBoton(titulo: Texto.t("export.compartir"), icono: "square.and.arrow.up")
            }
            .buttonStyle(EstiloBotonPrincipal())
            .accessibilityIdentifier(Identificadores.exportCompartir)
        }
        BotonSecundario(
            titulo: Texto.t(guardado == .guardada ? "export.guardada" : "export.guardar"),
            icono: guardado == .guardada ? "checkmark" : "square.and.arrow.down"
        ) { guardar() }
        .disabled(guardando || guardado == .guardada)
        .accessibilityIdentifier(Identificadores.exportGuardar)
    }

    /// Solo se escribe el archivo temporal si se puede compartir: sin él no hay botón.
    private func prepararArchivo() {
        guard archivo == nil, sePuedeCompartir else { return }
        archivo = try? Publicador.escribirTemporal(lista.publicacion)
        falloArchivo = archivo == nil
    }

    private func repetir() {
        repitiendo = true
        let datos = lista.publicacion.datos
        let documento = trabajo.documento, letraPequena = trabajo.letraPequena
        Task {
            verificacion = await Task.detached(priority: .userInitiated) {
                Verificador().verificar(datos: datos, documento: documento, letraPequena: letraPequena)
            }.value
            repitiendo = false
            prepararArchivo()
            anunciado = veredicto
            AccessibilityNotification.Announcement(textos.titulo).post()
        }
    }

    private func guardar() {
        guardando = true
        Task {
            let resultado = await GuardadoEnFotos.guardar(lista.publicacion.datos)
            guardado = resultado
            guardando = false
            guard resultado == .guardada else { return }
            AccessibilityNotification.Announcement(Texto.t("export.guardada")).post()
            try? await Task.sleep(for: .seconds(2))
            guardado = nil
        }
    }
}

/// La imagen final, con lo que aún se lee marcado.
private struct VistaPrevia: View {
    let imagen: ImagenTarjeta
    let marcas: [ZonaTapada]

    var body: some View {
        Image(decorative: imagen.cgImage, scale: 1)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    ForEach(marcas) { marca in
                        let rect = CGRect(
                            x: marca.rect.minX * proxy.size.width, y: marca.rect.minY * proxy.size.height,
                            width: marca.rect.width * proxy.size.width, height: marca.rect.height * proxy.size.height
                        )
                        ZStack {
                            Rectangle().stroke(Estilo.negro, lineWidth: 5)
                            Rectangle().stroke(Tema.Tinte.luz, lineWidth: 3)
                        }
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                    }
                }
            }
            .overlay { Rectangle().stroke(Estilo.filete, lineWidth: 1) }
            .accessibilityElement()
            .accessibilityLabel(Texto.t("export.vista.a11y"))
            .accessibilityAddTraits(.isImage)
    }
}
