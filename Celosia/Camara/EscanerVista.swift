import AVFoundation
import CelosiaKit
import SwiftUI
import VisionKit

/// Escáner a pantalla completa. Con VisionKit si está; si no, con la cámara propia y el mismo aspecto.
struct EscanerVista: View {
    @MainActor private static var conVisionKit: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    /// Hay alguna forma de escanear en este dispositivo.
    @MainActor static var compatible: Bool {
        DataScannerViewController.isSupported || AVCaptureDevice.default(for: .video) != nil
    }

    let leida: (CapturaTarjeta) -> Void

    @Environment(\.dismiss) private var cerrar
    @Environment(\.openURL) private var abrir
    @State private var camara: CamaraPropia?
    @State private var visionKit = false
    @State private var estado = Estado.preparando
    @State private var recuadro: CGRect?
    @State private var tamano: CGSize = .zero
    @State private var ajenoHasta: Date?
    @State private var linterna = false
    /// La última carga leída: hace falta verla dos veces, para no quedarse con un fotograma movido.
    @State private var anterior: String?
    @State private var entregada = false

    private enum Estado { case preparando, mirando, leida, sinPermiso, fallo }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if estado == .sinPermiso || estado == .fallo {
                sinCamara
            } else {
                imagen
                if let recuadro {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(.white, lineWidth: 3)
                        .frame(width: recuadro.width + 16, height: recuadro.height + 16)
                        .position(x: recuadro.midX, y: recuadro.midY)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            controles
        }
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .sensoryFeedback(.success, trigger: estado == .leida) { _, ahora in ahora }
        .task { empezar() }
        .onDisappear {
            _ = Self.poner(linterna: false)
            camara?.parar()
        }
        .task(id: ajenoHasta) {
            guard ajenoHasta != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { ajenoHasta = nil }
        }
    }

    private func empezar() {
        guard estado == .preparando else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted:
            estado = .sinPermiso
        default:
            if Self.conVisionKit {
                visionKit = true
            } else {
                let nueva = CamaraPropia { atender($0) }
                camara = nueva
                nueva.empezar()
            }
        }
    }

    // MARK: Lo que se ve

    @ViewBuilder private var imagen: some View {
        Group {
            if visionKit {
                EscanerVisionKit(
                    alEmpezar: { estado = $0 ? .mirando : .fallo },
                    alLeer: { carga, caja, foto in recibir(carga, caja: caja) { terminar($0, foto: foto) } }
                )
            } else if let camara {
                VistaPreviaCamara(sesion: camara.sesion)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { tamano = $0 }
        .ignoresSafeArea()
        .accessibilityElement()
        .accessibilityLabel(Texto.t("escaner.guia"))
        .accessibilityIdentifier(Identificadores.camaraVista)
    }

    private var controles: some View {
        VStack {
            HStack {
                redondo("xmark", "comun.cerrar") { cerrar() }
                    .accessibilityIdentifier(Identificadores.camaraCerrar)
                Spacer()
                if estado == .mirando, Self.hayLinterna {
                    redondo(
                        linterna ? "flashlight.on.fill" : "flashlight.off.fill",
                        linterna ? "escaner.linterna.apagar" : "escaner.linterna.encender"
                    ) { linterna = Self.poner(linterna: !linterna) }
                }
            }
            Spacer()
            if estado != .sinPermiso, estado != .fallo {
                pista
                if let camara {
                    Button { disparar(camara) } label: {
                        Circle().fill(.white).frame(width: 62, height: 62)
                            .padding(5)
                            .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
                    }
                    .disabled(estado != .mirando)
                    .padding(.top, 20)
                    .accessibilityLabel(Texto.t("escaner.disparar"))
                    .accessibilityIdentifier(Identificadores.camaraDisparo)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private var pista: some View {
        HStack(spacing: 8) {
            switch estado {
            case .preparando, .leida: ProgressView().tint(.white)
            default: EmptyView()
            }
            Text(Texto.t(ajenoHasta != nil ? "escaner.noBCBP" : estado == .leida ? "comun.cargando.leyendo" : "escaner.guia"))
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .background(.black.opacity(0.65), in: Capsule())
    }

    private var sinCamara: some View {
        ContentUnavailableView {
            Label(Texto.t(estado == .sinPermiso ? "escaner.sinPermiso" : "escaner.fallo"), systemImage: "camera")
        } description: {
            Text(Texto.t(estado == .sinPermiso ? "escaner.sinPermiso.cuerpo" : "escaner.fallo.cuerpo"))
        } actions: {
            if estado == .sinPermiso {
                Button(Texto.t("comun.ajustesSistema")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { abrir(url) }
                }
                .botonPrincipal()
            }
        }
        // Hueco para el botón de cerrar, que con la letra más grande quedaba encima del título.
        .safeAreaPadding(.top, 56)
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    private func redondo(_ icono: String, _ clave: String, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Image(systemName: icono)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.black.opacity(0.65), in: Circle())
        }
        .accessibilityLabel(Texto.t(clave))
    }

    // MARK: Lo que se lee

    private func atender(_ suceso: CamaraPropia.Suceso) {
        switch suceso {
        case .lista(let funciona):
            if estado == .preparando { estado = funciona ? .mirando : .fallo }
        case .nada:
            withAnimation(.easeOut(duration: 0.15)) { recuadro = nil }
        case .codigo(let lectura, let imagen):
            let caja = LecturaFotograma.enPantalla(lectura.caja, imagen: imagen.tamano, vista: tamano)
            recibir(lectura.carga, caja: caja) { documento in
                camara?.parar()
                estado = .leida
                leida(CapturaTarjeta(documento: documento, imagen: imagen))
            }
        }
    }

    private func recibir(_ carga: String, caja: CGRect, _ aceptar: (BCBPDocumento) -> Void) {
        guard estado == .mirando || estado == .preparando else { return }
        withAnimation(.snappy) { recuadro = caja }
        if let documento = try? ClasificadorLectura.tarjeta(texto: carga, referencia: Date()) {
            guard anterior == carga else {
                anterior = carga
                return
            }
            aceptar(documento)
        } else if ajenoHasta == nil {
            ajenoHasta = Date().addingTimeInterval(3)
            AccessibilityNotification.Announcement(Texto.t("escaner.noBCBP")).post()
        }
    }

    private func disparar(_ camara: CamaraPropia) {
        estado = .leida
        camara.disparar { leida(CapturaTarjeta(documento: nil, imagen: $0)) }
    }

    /// VisionKit da la foto aparte. Si tarda o falla, se sigue solo con lo leído.
    private func terminar(_ documento: BCBPDocumento, foto: @escaping @MainActor () async -> ImagenTarjeta?) {
        estado = .leida
        Task { entregar(documento, await foto()) }
        Task {
            try? await Task.sleep(for: .seconds(3))
            entregar(documento, nil)
        }
    }

    private func entregar(_ documento: BCBPDocumento, _ imagen: ImagenTarjeta?) {
        guard !entregada else { return }
        entregada = true
        leida(CapturaTarjeta(documento: documento, imagen: imagen))
    }

    // MARK: Linterna

    private static var hayLinterna: Bool { AVCaptureDevice.default(for: .video)?.hasTorch == true }

    /// Devuelve cómo ha quedado la linterna.
    private static func poner(linterna: Bool) -> Bool {
        guard let camara = AVCaptureDevice.default(for: .video), camara.hasTorch, camara.isTorchAvailable,
              (try? camara.lockForConfiguration()) != nil else { return false }
        defer { camara.unlockForConfiguration() }
        camara.torchMode = linterna ? .on : .off
        return linterna
    }
}

/// `DataScannerViewController` con las cuatro simbologías del formato.
private struct EscanerVisionKit: UIViewControllerRepresentable {
    typealias Foto = @MainActor () async -> ImagenTarjeta?

    let alEmpezar: (Bool) -> Void
    let alLeer: (String, CGRect, @escaping Foto) -> Void

    func makeCoordinator() -> Coordinador { Coordinador(self) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let escaner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.pdf417, .aztec, .qr, .dataMatrix])],
            qualityLevel: .accurate,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: true,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: false,
            isHighlightingEnabled: false
        )
        escaner.delegate = context.coordinator
        let avisar = alEmpezar
        Task { @MainActor in
            do {
                try escaner.startScanning()
                avisar(true)
            } catch {
                avisar(false)
            }
        }
        return escaner
    }

    func updateUIViewController(_ escaner: DataScannerViewController, context: Context) { context.coordinator.vista = self }

    static func dismantleUIViewController(_ escaner: DataScannerViewController, coordinator: Coordinador) {
        escaner.stopScanning()
    }

    @MainActor
    final class Coordinador: NSObject, DataScannerViewControllerDelegate {
        var vista: EscanerVisionKit
        init(_ vista: EscanerVisionKit) { self.vista = vista }

        func dataScanner(_ escaner: DataScannerViewController, didAdd nuevos: [RecognizedItem], allItems: [RecognizedItem]) {
            avisar(nuevos, escaner)
        }

        func dataScanner(_ escaner: DataScannerViewController, didUpdate cambiados: [RecognizedItem], allItems: [RecognizedItem]) {
            avisar(cambiados, escaner)
        }

        func dataScanner(
            _ escaner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
        ) {
            vista.alEmpezar(false)
        }

        private func avisar(_ elementos: [RecognizedItem], _ escaner: DataScannerViewController) {
            for elemento in elementos {
                guard case .barcode(let codigo) = elemento, let carga = codigo.payloadStringValue else { continue }
                let puntos = [codigo.bounds.topLeft, codigo.bounds.topRight, codigo.bounds.bottomLeft, codigo.bounds.bottomRight]
                let caja = puntos.dropFirst().reduce(CGRect(origin: puntos[0], size: .zero)) {
                    $0.union(CGRect(origin: $1, size: .zero))
                }
                vista.alLeer(carga, caja) { [weak escaner] in
                    // Pasar por JPEG endereza la foto y la deja al tamaño máximo de siempre.
                    guard let foto = try? await escaner?.capturePhoto(), let datos = foto.jpegData(compressionQuality: 0.95)
                    else { return nil }
                    return try? ImagenTarjeta(datos: datos)
                }
            }
        }
    }
}
