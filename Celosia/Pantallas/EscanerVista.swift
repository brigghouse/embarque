import AVFoundation
import CelosiaKit
import SwiftUI
import VisionKit

/// P3 · Escáner a pantalla completa. Oscuro en los dos modos.
struct EscanerVista: View {
    /// Falso en el simulador y en dispositivos sin la cámara necesaria.
    @MainActor static var compatible: Bool { DataScannerViewController.isSupported }

    let leida: (BCBPDocumento) -> Void

    @Environment(\.dismiss) private var cerrar
    @State private var listo = false
    @State private var esquinas: [CGPoint] = []
    @State private var ajenoHasta: Date?
    @State private var intentosAjenos = 0
    @State private var terminado = false
    @State private var linterna = false
    @State private var fallo = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CamaraEscaner(
                alEmpezar: { funciona in
                    listo = funciona
                    fallo = !funciona
                },
                alLeer: recibir
            )
            .ignoresSafeArea()
            .accessibilityHidden(true)
            GuiaEscaner(esquinas: esquinas)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            VStack {
                HStack {
                    redondo("xmark", Texto.t("comun.cerrar")) { cerrar() }
                        .accessibilityIdentifier(Identificadores.cerrar)
                    Spacer()
                    if Self.hayLinterna {
                        redondo(
                            linterna ? "flashlight.on.fill" : "flashlight.off.fill",
                            Texto.t(linterna ? "escaner.linterna.apagar" : "escaner.linterna.encender")
                        ) { linterna = Self.poner(linterna: !linterna) }
                    }
                }
                Spacer()
                pildora.padding(.bottom, Tema.Hueco.xl)
            }
            .padding(.horizontal, Tema.Hueco.l)
            .padding(.top, Tema.Hueco.xs)
        }
        .statusBarHidden()
        .sensoryFeedback(.warning, trigger: intentosAjenos)
        .sensoryFeedback(.success, trigger: terminado)
        .onDisappear { _ = Self.poner(linterna: false) }
        .task(id: ajenoHasta) {
            guard ajenoHasta != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { ajenoHasta = nil }
        }
    }

    private func recibir(_ carga: String, _ nuevas: [CGPoint]) {
        guard !terminado else { return }
        withAnimation(Tema.Movimiento.muelle) { esquinas = nuevas }
        if let documento = try? ClasificadorLectura.tarjeta(texto: carga, referencia: Date()) {
            terminado = true
            leida(documento)
        } else if ajenoHasta == nil {
            ajenoHasta = Date().addingTimeInterval(3)
            intentosAjenos += 1
            AccessibilityNotification.Announcement(Texto.t("escaner.noBCBP")).post()
        }
    }

    private var pildora: some View {
        HStack(spacing: Tema.Hueco.s) {
            if fallo {
                Text(Texto.t("escaner.fallo"))
            } else if !listo {
                Cargando(texto: Texto.t("escaner.preparando"), enLinea: true)
            } else if ajenoHasta != nil {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Tema.Tinte.luz)
                Text(Texto.t("escaner.noBCBP"))
            } else {
                Text(Texto.t("escaner.guia"))
            }
        }
        .font(Tema.Letra.nota)
        .foregroundStyle(.white)
        .padding(.vertical, Tema.Hueco.s)
        .padding(.horizontal, Tema.Hueco.m)
        .background(Estilo.negro.opacity(0.85), in: RoundedRectangle(cornerRadius: Tema.Forma.radioControl))
        .environment(\.colorScheme, .dark)
    }

    private func redondo(_ icono: String, _ etiqueta: String, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Image(systemName: icono)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: Tema.Forma.toque, height: Tema.Forma.toque)
                .background(Estilo.negro.opacity(0.7), in: Circle())
        }
        .accessibilityLabel(etiqueta)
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

/// Cuatro esquinas en L. Con un código a la vista se ajustan a él.
private struct GuiaEscaner: View {
    let esquinas: [CGPoint]

    var body: some View {
        GeometryReader { proxy in
            let rect = marco(proxy.size)
            ZStack {
                EsquinasEnL().stroke(Estilo.negro, style: StrokeStyle(lineWidth: 5, lineCap: .square))
                EsquinasEnL().stroke(Tema.Tinte.luz, style: StrokeStyle(lineWidth: 3, lineCap: .square))
            }
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
        }
    }

    private func marco(_ tamano: CGSize) -> CGRect {
        let xs = esquinas.map(\.x), ys = esquinas.map(\.y)
        if let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max(), x1 - x0 > 40, y1 - y0 > 30 {
            return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0).insetBy(dx: -10, dy: -10)
        }
        let ancho = min(300, tamano.width - 40)
        return CGRect(x: (tamano.width - ancho) / 2, y: (tamano.height - 200) / 2, width: ancho, height: 200)
    }
}

private struct EsquinasEnL: Shape {
    func path(in rect: CGRect) -> Path {
        var trazo = Path()
        let brazo = min(28, min(rect.width, rect.height) / 2)
        for esquina in Esquina.allCases {
            let punto = esquina.punto(en: rect)
            let haciaX: CGFloat = punto.x == rect.minX ? brazo : -brazo
            let haciaY: CGFloat = punto.y == rect.minY ? brazo : -brazo
            trazo.move(to: CGPoint(x: punto.x + haciaX, y: punto.y))
            trazo.addLine(to: punto)
            trazo.addLine(to: CGPoint(x: punto.x, y: punto.y + haciaY))
        }
        return trazo
    }
}

/// `DataScannerViewController` con las cuatro simbologías del formato.
private struct CamaraEscaner: UIViewControllerRepresentable {
    let alEmpezar: (Bool) -> Void
    let alLeer: (String, [CGPoint]) -> Void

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
        var vista: CamaraEscaner
        init(_ vista: CamaraEscaner) { self.vista = vista }

        func dataScanner(_ escaner: DataScannerViewController, didAdd nuevos: [RecognizedItem], allItems: [RecognizedItem]) {
            avisar(nuevos)
        }

        func dataScanner(_ escaner: DataScannerViewController, didUpdate cambiados: [RecognizedItem], allItems: [RecognizedItem]) {
            avisar(cambiados)
        }

        func dataScanner(
            _ escaner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
        ) {
            vista.alEmpezar(false)
        }

        private func avisar(_ elementos: [RecognizedItem]) {
            for elemento in elementos {
                guard case .barcode(let codigo) = elemento, let carga = codigo.payloadStringValue else { continue }
                let caja = codigo.bounds
                vista.alLeer(carga, [caja.topLeft, caja.topRight, caja.bottomLeft, caja.bottomRight])
            }
        }
    }
}
