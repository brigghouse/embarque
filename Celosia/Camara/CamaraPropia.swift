import AVFoundation
import CelosiaKit
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// Lo que da el escáner. Con imagen, la tarjeta se puede tapar sin elegir otra foto.
struct CapturaTarjeta: Sendable {
    var documento: BCBPDocumento?
    var imagen: ImagenTarjeta?
}

/// Lectura de un fotograma, aparte de la cámara para poder probarla.
enum LecturaFotograma {
    static func contexto() -> CIContext { CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()]) }

    static func imagen(_ buffer: CVPixelBuffer, contexto: CIContext) -> ImagenTarjeta? {
        let fotograma = CIImage(cvPixelBuffer: buffer)
        return contexto.createCGImage(fotograma, from: fotograma.extent).map(ImagenTarjeta.init(cgImage:))
    }

    /// Busca un código y, si la escena está oscura, otra vez con la imagen aclarada.
    /// Devuelve también la imagen en la que se leyó: es la que luego se puede tapar.
    static func leer(_ imagen: ImagenTarjeta, contexto: CIContext) -> (codigo: LecturaCodigo, imagen: ImagenTarjeta)? {
        if let lectura = LectorCodigos.leerFotograma(imagen) { return (lectura, imagen) }
        guard let clara = aclarada(imagen, contexto: contexto), let lectura = LectorCodigos.leerFotograma(clara) else { return nil }
        return (lectura, clara)
    }

    /// `nil` si ya tiene luz de sobra.
    private static func aclarada(_ imagen: ImagenTarjeta, contexto: CIContext) -> ImagenTarjeta? {
        let original = CIImage(cgImage: imagen.cgImage)
        let maximo = CIFilter.areaMaximum()
        maximo.inputImage = original
        maximo.extent = original.extent
        guard let salida = maximo.outputImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        contexto.render(salida, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                        format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        let blanco = CGFloat(pixel[0...2].max() ?? 0) / 255
        guard blanco > 0.05, blanco < 0.6 else { return nil }
        // El papel pasa a blanco. Se trabaja en los valores tal cual, sin gestión de color.
        let ganancia = 0.95 / blanco
        let matriz = CIFilter.colorMatrix()
        matriz.inputImage = original
        matriz.rVector = CIVector(x: ganancia, y: 0, z: 0, w: 0)
        matriz.gVector = CIVector(x: 0, y: ganancia, z: 0, w: 0)
        matriz.bVector = CIVector(x: 0, y: 0, z: ganancia, w: 0)
        guard let clara = matriz.outputImage else { return nil }
        return contexto.createCGImage(clara, from: original.extent).map(ImagenTarjeta.init(cgImage:))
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
    private let contexto = LecturaFotograma.contexto()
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
            if let lectura = LecturaFotograma.leer(imagen, contexto: contexto) {
                enviar(.codigo(lectura.codigo, lectura.imagen))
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
