import AVFoundation
import CelosiaKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Inicio: las formas de leer una tarjeta, las muestras y los vuelos guardados.
struct InicioVista: View {
    private enum Origen { case foto, archivo, muestra, camara }
    private enum Destino: Hashable {
        case tarjeta(SesionTarjeta)
        case tapar(TrabajoTapado)
        case historial
    }
    private enum Hoja: Identifiable {
        /// La lectura va dentro: si la hoja la tomase del estado, la primera vez enseñaría la anterior.
        case lectura(Lectura)
        case pegar, ajustes

        var id: AnyHashable {
            switch self {
            case .lectura(let lectura): ObjectIdentifier(lectura)
            case .pegar: "pegar"
            case .ajustes: "ajustes"
            }
        }
    }

    @State private var camino: [Destino] = []
    @State private var hoja: Hoja?
    @State private var escanerAbierto = false
    @State private var origen = Origen.foto
    @State private var eligiendoFoto = false
    @State private var foto: PhotosPickerItem?
    @State private var eligiendoArchivo = false
    @State private var camara = EstadoCamara.actual
    @State private var tarea: Task<Void, Never>?
    /// Qué abrir cuando la hoja termine de cerrarse.
    @State private var alCerrar: (() -> Void)?
    @State private var lanzamientoAtendido = false
    @Environment(Historial.self) private var historial
    @Environment(\.scenePhase) private var fase

    var body: some View {
        NavigationStack(path: $camino) {
            List {
                Section {
                    Text(Texto.t("inicio.titulo"))
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                        .accessibilityIdentifier(Identificadores.inicioTitulo)
                }
                Section {
                    if camara != .noHay { fila("photo", "inicio.foto", Identificadores.inicioFoto) { eligiendoFoto = true } }
                    fila("folder", "inicio.archivo", Identificadores.inicioArchivo) { eligiendoArchivo = true }
                    fila("doc.on.clipboard", "inicio.pegar", Identificadores.inicioPegar) { hoja = .pegar }
                }
                Section {
                    CarruselMuestras { muestra in leer(.muestra) { muestra.datos() } }
                        .listRowInsets(EdgeInsets())
                } header: {
                    Text(Texto.t("inicio.muestras.titulo"))
                } footer: {
                    Text(Texto.t("inicio.muestras.nota"))
                }
                .headerProminence(.increased)
                Section {
                    NavigationLink(value: Destino.historial) {
                        Label(Texto.t("historial.titulo"), systemImage: "bookmark").badge(historial.vuelos.count)
                    }
                    .accessibilityIdentifier(Identificadores.inicioHistorial)
                }
            }
            .barraInferior { principal }
            .navigationTitle("Celosía")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(Texto.t("inicio.ajustes"), systemImage: "gearshape") { hoja = .ajustes }
                        .accessibilityIdentifier(Identificadores.inicioAjustes)
                }
            }
            .navigationDestination(for: Destino.self) { destino in
                switch destino {
                case .tarjeta(let sesion): ResultadoVista(sesion: sesion)
                case .tapar(let trabajo): EditorVista(trabajo: trabajo)
                case .historial: HistorialVista()
                }
            }
        }
        .sheet(item: $hoja, onDismiss: hojaCerrada) { hoja in
            switch hoja {
            case .lectura(let lectura):
                LecturaVista(lectura: lectura, otra: elegirOtra, tapar: taparAMano) { self.hoja = nil }
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Color(.systemBackground))
            case .pegar:
                PegarVista { documento in
                    alCerrar = { camino.append(.tarjeta(SesionTarjeta(documento: documento))) }
                    self.hoja = nil
                }
            case .ajustes:
                AjustesVista()
            }
        }
        .fullScreenCover(isPresented: $escanerAbierto, onDismiss: hojaCerrada) {
            EscanerVista { captura in
                alCerrar = { recibir(captura) }
                escanerAbierto = false
            }
        }
        .photosPicker(isPresented: $eligiendoFoto, selection: $foto, matching: .images)
        .selectorDeArchivos(mostrar: $eligiendoArchivo, tipos: [.image, .pdf]) { url in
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

    /// Escanear; sin cámara, elegir una foto.
    @ViewBuilder private var principal: some View {
        if camara == .noHay {
            Button { eligiendoFoto = true } label: {
                EtiquetaAncha(titulo: Texto.t("inicio.foto"), icono: "photo")
            }
            .botonPrincipal()
            .accessibilityIdentifier(Identificadores.inicioFoto)
        } else {
            Button(action: escanear) {
                EtiquetaAncha(titulo: Texto.t("inicio.escanear"), icono: "barcode.viewfinder")
            }
            .botonPrincipal()
            .accessibilityIdentifier(Identificadores.inicioEscanear)
        }
    }

    private func fila(_ icono: String, _ clave: String, _ id: String, _ hacer: @escaping () -> Void) -> some View {
        Button(action: hacer) {
            Label {
                Text(Texto.t(clave)).foregroundStyle(Color.primary)
            } icon: {
                Image(systemName: icono)
            }
        }
        .accessibilityIdentifier(id)
    }

    // MARK: Acciones

    /// Con el permiso denegado también se abre: allí se explica cómo darlo.
    private func escanear() {
        Task {
            if camara == .sinPreguntar { _ = await AVCaptureDevice.requestAccess(for: .video) }
            camara = .actual
            escanerAbierto = true
        }
    }

    private func leer(_ origen: Origen, _ datos: @escaping @Sendable () async throws -> Data?) {
        leer(origen) { await $0.analizar(datos) }
    }

    /// Lo que trae el escáner: la imagen se analiza para poder taparla sin pedir otra foto.
    private func recibir(_ captura: CapturaTarjeta) {
        if let imagen = captura.imagen {
            leer(.camara, respaldo: captura.documento) { await $0.analizar(imagen) }
        } else if let documento = captura.documento {
            camino.append(.tarjeta(SesionTarjeta(documento: documento)))
        }
    }

    /// Abre la hoja de lectura, analiza y, si hay tarjeta, pasa al resultado.
    /// - Parameter respaldo: lo que ya leyó la cámara, por si en la imagen quieta no se lee.
    private func leer(
        _ origen: Origen, respaldo: BCBPDocumento? = nil, _ analizar: @escaping @MainActor (Lectura) async -> Void
    ) {
        self.origen = origen
        let actual = Lectura()
        let suya = Hoja.lectura(actual)
        hoja = suya
        tarea?.cancel()
        tarea = Task {
            await analizar(actual)
            guard !Task.isCancelled, hoja?.id == suya.id else { return }
            let sesion: SesionTarjeta
            if let analisis = actual.analisis, let documento = analisis.documento {
                sesion = SesionTarjeta(documento: documento, analisis: analisis)
            } else if let respaldo {
                sesion = SesionTarjeta(documento: respaldo)
            } else {
                return
            }
            alCerrar = { camino.append(.tarjeta(sesion)) }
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
            case .camara: escanerAbierto = true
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
        defer { CopiaTemporal.borrar(url) }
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

/// Tarjetas de muestra, en una fila que se desplaza de lado.
private struct CarruselMuestras: View {
    let abrir: (Muestra) -> Void
    @State private var miniaturas: [String: CGImage] = [:]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(Muestra.todas) { muestra in
                    Button { abrir(muestra) } label: { tarjeta(muestra) }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("muestra.\(muestra.id)")
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .contentMargins(.vertical, 16, for: .scrollContent)
        .accessibilityIdentifier(Identificadores.inicioMuestras)
        .task {
            for muestra in Muestra.todas where miniaturas[muestra.id] == nil {
                miniaturas[muestra.id] = muestra.miniatura(lado: 900)
            }
        }
    }

    private func tarjeta(_ muestra: Muestra) -> some View {
        let forma = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return VStack(alignment: .leading, spacing: 8) {
            Color(.tertiarySystemFill)
                .overlay {
                    if let imagen = miniaturas[muestra.id] {
                        Image(decorative: imagen, scale: 1).resizable().interpolation(.high)
                    }
                }
                .aspectRatio(2400.0 / 990, contentMode: .fit)
                .clipShape(forma)
                .overlay { forma.strokeBorder(Color(.separator), lineWidth: 0.5) }
            VStack(alignment: .leading, spacing: 2) {
                Text(muestra.nombre).font(.subheadline.weight(.medium))
                Text(Texto.t("inicio.muestra.\(muestra.id)")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .frame(width: 268)
        .contentShape(Rectangle())
    }
}

/// Si se puede escanear. Vale cualquier cámara: sin VisionKit se usa la pantalla propia.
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
}
