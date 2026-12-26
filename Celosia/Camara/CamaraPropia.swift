import AVFoundation
import CelosiaKit
import CoreImage
import SwiftUI

/// Lo que da el escáner. Con imagen, la tarjeta se puede tapar sin elegir otra foto.
struct CapturaTarjeta: Sendable {
    var documento: BCBPDocumento?
    var imagen: ImagenTarjeta?
}

/// Lectura de un fotograma, aparte de la cámara para poder probarla.
enum LecturaFotograma {
    static func imagen(_ buffer: CVPixelBuffer, contexto: CIContext) -> ImagenTarjeta? {
        let fotograma = CIImage(cvPixelBuffer: buffer)
        return contexto.createCGImage(fotograma, from: fotograma.extent).map(ImagenTarjeta.init(cgImage:))
    }

    /// De la imagen (0 a 1) a la vista que la enseña llenando todo el hueco.
    static func enPantalla(_ caja: CGRect, imagen: CGSize, vista: CGSize) -> CGRect {
        guard imagen.width > 0, imagen.height > 0 else { return .zero }
        let escala = max(vista.width / imagen.width, vista.height / imagen.height)
        let ancho = imagen.width * escala, alto = imagen.height * escala
        return CGRect(
            x: (vista.width - ancho) / 2 + caja.minX * ancho, y: (vista.height - alto) / 2 + caja.minY * alto,
            width: caja.width * ancho, height: caja.height * alto
        )
    }
}

/// Cámara con AVFoundation y Vision, para cuando VisionKit no está. Vive entera en su cola:
/// mira un fotograma cada vez y descarta los que llegan mientras tanto. No graba nada.
final class CamaraPropia: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum Suceso: Sendable {
        case lista(Bool)
        case codigo(LecturaCodigo, ImagenTarjeta)
        case nada
    }

    let sesion = AVCaptureSession()
    private let cola = DispatchQueue(label: "com.brighouse.celosia.camara", qos: .userInitiated)
    private let salida = AVCaptureVideoDataOutput()
    private let contexto = CIContext(options: [.cacheIntermediates: false])
    private let avisar: @MainActor @Sendable (Suceso) -> Void
    private var preparada = false
    private var parada = false
    private var disparo: (@MainActor @Sendable (ImagenTarjeta?) -> Void)?

    init(avisar: @escaping @MainActor @Sendable (Suceso) -> Void) {
        self.avisar = avisar
    }

    func empezar() {
        cola.async { [self] in
            parada = false
            if !preparada { preparada = preparar() }
            if preparada, !sesion.isRunning { sesion.startRunning() }
            enviar(.lista(preparada))
        }
    }

    func parar() {
        cola.async { [self] in
            parada = true
            disparo = nil
            if sesion.isRunning { sesion.stopRunning() }
        }
    }

    /// Entrega el próximo fotograma tal cual.
    func disparar(_ entregar: @escaping @MainActor @Sendable (ImagenTarjeta?) -> Void) {
        cola.async { [self] in disparo = entregar }
    }

    private func enviar(_ suceso: Suceso) {
        Task { @MainActor [avisar] in avisar(suceso) }
    }

    private func preparar() -> Bool {
        guard let camara = AVCaptureDevice.default(for: .video),
              let entrada = try? AVCaptureDeviceInput(device: camara) else { return false }
        sesion.beginConfiguration()
        defer { sesion.commitConfiguration() }
        guard sesion.canAddInput(entrada) else { return false }
        sesion.addInput(entrada)
        // Con más resolución, la foto que se tapa después se lee mejor.
        for preset in [AVCaptureSession.Preset.hd4K3840x2160, .hd1920x1080, .high] where sesion.canSetSessionPreset(preset) {
            sesion.sessionPreset = preset
            break
        }
        salida.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        salida.alwaysDiscardsLateVideoFrames = true
        salida.setSampleBufferDelegate(self, queue: cola)
        guard sesion.canAddOutput(salida) else { return false }
        sesion.addOutput(salida)
        // La app es solo vertical y el sensor va tumbado.
        if let conexion = salida.connection(with: .video), conexion.isVideoRotationAngleSupported(90) {
            conexion.videoRotationAngle = 90
        }
        return true
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput muestra: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !parada, let buffer = CMSampleBufferGetImageBuffer(muestra) else { return }
        autoreleasepool {
            guard let imagen = LecturaFotograma.imagen(buffer, contexto: contexto) else { return }
            if let entregar = disparo {
                disparo = nil
                parada = true
                Task { @MainActor in entregar(imagen) }
                return
            }
            if let lectura = LectorCodigos.leerFotograma(imagen) {
                enviar(.codigo(lectura, imagen))
            } else {
                enviar(.nada)
            }
        }
    }
}

/// Lo que ve la cámara, a pantalla completa.
struct VistaPreviaCamara: UIViewRepresentable {
    let sesion: AVCaptureSession

    final class Vista: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var capa: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> Vista {
        let vista = Vista()
        vista.backgroundColor = .black
        vista.capa?.videoGravity = .resizeAspectFill
        vista.capa?.session = sesion
        return vista
    }

    func updateUIView(_ vista: Vista, context: Context) {}
}
