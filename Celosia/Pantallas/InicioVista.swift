import AVFoundation
import CelosiaKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// P2 · Inicio: las cuatro formas de leer una tarjeta y las muestras.
struct InicioVista: View {
    private enum Origen { case foto, archivo, muestra }
    private enum Destino: Hashable {
        case tarjeta(SesionTarjeta)
        case tapar(TrabajoTapado)
    }
    private enum Hoja: String, Identifiable {
        case lectura, pegar, historial, ajustes
        var id: String { rawValue }
    }

    @State private var camino: [Destino] = []
    @State private var hoja: Hoja?
    @State private var escanerAbierto = false
    @State private var lectura = Lectura()
    @State private var origen = Origen.foto
    @State private var eligiendoFoto = false
    @State private var foto: PhotosPickerItem?
    @State private var eligiendoArchivo = false
    @State private var camara = EstadoCamara.actual
    @State private var tarea: Task<Void, Never>?
    /// Qué abrir cuando la hoja termine de cerrarse.
    @State private var alCerrar: (() -> Void)?
    @State private var lanzamientoAtendido = false
    @Environment(\.openURL) private var abrir
    @Environment(\.scenePhase) private var fase

    var body: some View {
        NavigationStack(path: $camino) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BloqueCelosia().frame(height: 96)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Texto.t("inicio.titulo"))
                            .font(Tema.Letra.titular)
                            .foregroundStyle(Tema.Tinte.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, Tema.Hueco.m)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier(Identificadores.inicioTitulo)
                        Text(Texto.t("inicio.subtitulo"))
                            .font(Tema.Letra.cuerpo)
                            .foregroundStyle(Tema.Tinte.tinta2)
                            .padding(.top, Tema.Hueco.xs)
                        acciones.padding(.top, Tema.Hueco.xl)
                        muestras.padding(.top, Tema.Hueco.xs)
                    }
                    .padding(.horizontal, Tema.Hueco.l)
                    .padding(.bottom, Tema.Hueco.xxl)
                    .anchoDeContenido()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { hoja = .historial } label: { Image(systemName: "clock.arrow.circlepath") }
                        .accessibilityLabel(Texto.t("inicio.historial"))
                        .accessibilityIdentifier(Identificadores.inicioHistorial)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { hoja = .ajustes } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel(Texto.t("inicio.ajustes"))
                        .accessibilityIdentifier(Identificadores.inicioAjustes)
                }
            }
            .pantallaCelosia()
            .navigationDestination(for: Destino.self) { destino in
                switch destino {
                case .tarjeta(let sesion): ResultadoVista(sesion: sesion)
                case .tapar(let trabajo): EditorVista(trabajo: trabajo)
                }
            }
        }
        .tint(Tema.Tinte.persiana)
        .sheet(item: $hoja, onDismiss: hojaCerrada) { hoja in
            switch hoja {
            case .lectura:
                LecturaVista(lectura: lectura, otra: elegirOtra, tapar: taparAMano) { self.hoja = nil }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            case .pegar:
                PegarVista { documento in
                    alCerrar = { camino.append(.tarjeta(SesionTarjeta(documento: documento))) }
                    self.hoja = nil
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            case .historial:
                HistorialVista()
            case .ajustes:
                AjustesVista()
            }
        }
        .fullScreenCover(isPresented: $escanerAbierto, onDismiss: hojaCerrada) {
            EscanerVista { documento in
                alCerrar = { camino.append(.tarjeta(SesionTarjeta(documento: documento))) }
                escanerAbierto = false
            }
        }
        .photosPicker(isPresented: $eligiendoFoto, selection: $foto, matching: .images)
        .fileImporter(isPresented: $eligiendoArchivo, allowedContentTypes: [.image, .pdf]) { resultado in
            guard case .success(let url) = resultado else { return }
            leer(.archivo) { try Self.contenido(de: url) }
        }
        .onChange(of: foto) { _, nueva in
            guard let nueva else { return }
            foto = nil
            leer(.foto) { try await nueva.loadTransferable(type: Data.self) }
        }
        .onChange(of: fase) { _, nueva in
            if nueva == .active { camara = .actual }
        }
        .onAppear(perform: atenderLanzamiento)
    }

    // MARK: Contenido

    private var acciones: some View {
        ResguardoPartido {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: escanear) {
                    FilaAccion(
                        icono: "barcode.viewfinder", titulo: Texto.t("inicio.escanear"),
                        subtitulo: camara.motivo ?? Texto.t("inicio.escanear.sub"),
                        destacada: true, activa: camara.motivo == nil
                    )
                }
                .buttonStyle(EstiloFila())
                .disabled(camara.motivo != nil)
                .accessibilityIdentifier(Identificadores.inicioEscanear)
                if camara == .denegada {
                    BotonTexto(titulo: Texto.t("comun.ajustesSistema")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { abrir(url) }
                    }
                    .padding(.leading, 60)
                    .padding(.bottom, Tema.Hueco.xs)
                }
            }
        } matriz: {
            VStack(spacing: 0) {
                accion("photo", "inicio.foto", Identificadores.inicioFoto) { eligiendoFoto = true }
                Filete()
                accion("doc", "inicio.archivo", Identificadores.inicioArchivo) { eligiendoArchivo = true }
                Filete()
                accion("doc.on.clipboard", "inicio.pegar", Identificadores.inicioPegar) { hoja = .pegar }
            }
        }
    }

    private func accion(_ icono: String, _ clave: String, _ id: String, _ hacer: @escaping () -> Void) -> some View {
        Button(action: hacer) {
            FilaAccion(icono: icono, titulo: Texto.t(clave), subtitulo: Texto.t(clave + ".sub"))
        }
        .buttonStyle(EstiloFila())
        .accessibilityIdentifier(id)
    }

    private var muestras: some View {
        VStack(alignment: .leading, spacing: 0) {
            CabeceraGrupo(Texto.t("inicio.muestras.titulo"))
            Resguardo(relleno: 0) {
                VStack(spacing: 0) {
                    ForEach(Muestra.todas) { muestra in
                        if muestra != Muestra.todas.first { Filete() }
                        fila(muestra)
                    }
                }
            }
            Text(Texto.t("inicio.muestras.nota"))
                .font(Tema.Letra.pie)
                .foregroundStyle(Estilo.tinta3)
                .padding(.top, Tema.Hueco.xs)
                .padding(.horizontal, Tema.Hueco.m)
        }
    }

    private func fila(_ muestra: Muestra) -> some View {
        Button {
            leer(.muestra) { muestra.datos() }
        } label: {
            HStack(spacing: Tema.Hueco.s) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: muestra.origen + " " + muestra.destino)
                        .font(Tema.Letra.dato)
                        .foregroundStyle(Tema.Tinte.tinta)
                    Text(Texto.t("inicio.muestra.\(muestra.id)"))
                        .font(Tema.Letra.nota)
                        .foregroundStyle(Tema.Tinte.tinta2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: Tema.Hueco.xs)
                Rotulo(Texto.t("inicio.muestra.rotulo"))
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Estilo.tinta3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Tema.Hueco.m)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: Tema.Forma.altoFila, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(EstiloFila())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("muestra.\(muestra.id)")
    }

    // MARK: Acciones

    private func escanear() {
        switch camara {
        case .lista:
            escanerAbierto = true
        case .sinPreguntar:
            Task {
                _ = await AVCaptureDevice.requestAccess(for: .video)
                camara = .actual
                if camara == .lista { escanerAbierto = true }
            }
        case .denegada, .noHay:
            break
        }
    }

    /// Abre la hoja de lectura, analiza y, si hay tarjeta, pasa a P4.
    private func leer(_ origen: Origen, _ datos: @escaping @Sendable () async throws -> Data?) {
        self.origen = origen
        lectura = Lectura()
        let actual = lectura
        hoja = .lectura
        tarea?.cancel()
        tarea = Task {
            await actual.analizar(datos)
            guard !Task.isCancelled, hoja == .lectura, let analisis = actual.analisis, let documento = analisis.documento
            else { return }
            alCerrar = { camino.append(.tarjeta(SesionTarjeta(documento: documento, analisis: analisis))) }
            hoja = nil
        }
    }

    private func hojaCerrada() {
        let siguiente = alCerrar
        alCerrar = nil
        if siguiente == nil { tarea?.cancel() }
        siguiente?()
    }

    private func elegirOtra() {
        let origen = origen
        alCerrar = {
            switch origen {
            case .foto: eligiendoFoto = true
            case .archivo: eligiendoArchivo = true
            case .muestra: break
            }
        }
        hoja = nil
    }

    private func taparAMano(_ analisis: AnalisisTarjeta) {
        alCerrar = { camino.append(.tapar(TrabajoTapado(analisis))) }
        hoja = nil
    }

    /// Lee el archivo elegido. No lo copia ni guarda ninguna referencia.
    nonisolated private static func contenido(de url: URL) throws -> Data {
        let acceso = url.startAccessingSecurityScopedResource()
        defer { if acceso { url.stopAccessingSecurityScopedResource() } }
        return try Data(contentsOf: url)
    }

    private func atenderLanzamiento() {
        guard !lanzamientoAtendido else { return }
        lanzamientoAtendido = true
        if let recurso = Lanzamiento.importar {
            leer(.archivo) {
                Bundle.main.url(forResource: recurso, withExtension: nil).flatMap { try? Data(contentsOf: $0) }
            }
        }
        #if DEBUG
        if let recurso = Lanzamiento.compartir, let url = Bundle.main.url(forResource: recurso, withExtension: nil) {
            Task {
                try? await Task.sleep(for: .seconds(1))
                let escena = UIApplication.shared.connectedScenes.first as? UIWindowScene
                escena?.keyWindow?.rootViewController?.present(
                    UIActivityViewController(activityItems: [url], applicationActivities: nil), animated: true
                )
            }
        }
        #endif
    }
}

/// Si se puede escanear y, si no, por qué.
enum EstadoCamara {
    case lista, sinPreguntar, denegada, noHay

    @MainActor static var actual: EstadoCamara {
        guard EscanerVista.compatible else { return .noHay }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .lista
        case .notDetermined: return .sinPreguntar
        default: return .denegada
        }
    }

    var motivo: String? {
        switch self {
        case .lista, .sinPreguntar: nil
        case .denegada: Texto.t("inicio.sinCamara.permiso")
        case .noHay: Texto.t("inicio.sinCamara.simulador")
        }
    }
}
