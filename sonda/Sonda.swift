import AVFoundation
import CoreML
import SwiftUI
import Vision
import VisionKit

@main struct SondaApp: App { var body: some Scene { WindowGroup { Pantalla() } } }

struct Pantalla: View {
    @StateObject var c = Camara()
    var body: some View {
        ZStack(alignment: .bottom) {
            Vista(sesion: c.sesion).ignoresSafeArea()
            Text(c.texto).font(.footnote.monospaced()).padding().background(.thinMaterial)
                .accessibilityIdentifier(c.texto.hasPrefix("LEIDO") ? "leido" : "lectura")
        }.task { await c.arrancar() }
    }
}

struct Vista: UIViewRepresentable {
    let sesion: AVCaptureSession
    final class V: UIView { override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self } }
    func makeUIView(context: Context) -> V {
        let v = V(); let l = v.layer as! AVCaptureVideoPreviewLayer
        l.session = sesion; l.videoGravity = .resizeAspectFill; return v
    }
    func updateUIView(_ v: V, context: Context) {}
}

final class Camara: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    @Published var texto = "sin arrancar"
    let sesion = AVCaptureSession(); let cola = DispatchQueue(label: "c"); var n = 0
    func anota(_ s: String) {
        NSLog("SONDA %@", s)
        let f = URL.documentsDirectory.appending(path: "sonda.txt")
        let previo = (try? String(contentsOf: f, encoding: .utf8)) ?? ""
        if !previo.hasSuffix(s + "\n") { try? (previo + s + "\n").write(to: f, atomically: true, encoding: .utf8) }
        DispatchQueue.main.async { self.texto = s }
    }
    func arrancar() async {
        let ok = await AVCaptureDevice.requestAccess(for: .video)
        let (a, b) = await MainActor.run { (DataScannerViewController.isSupported, VNDocumentCameraViewController.isSupported) }
        let d = AVCaptureDevice.default(for: .video)
        anota("permiso=\(ok) dataScanner=\(a) documentos=\(b) dispositivo=\(d?.localizedName ?? "ninguno")")
        guard let d, let e = try? AVCaptureDeviceInput(device: d) else { anota("sin entrada"); return }
        let s = AVCaptureVideoDataOutput(); s.setSampleBufferDelegate(self, queue: cola)
        s.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        sesion.beginConfiguration()
        if sesion.canAddInput(e) { sesion.addInput(e) } else { anota("no admite entrada") }
        if sesion.canAddOutput(s) { sesion.addOutput(s) } else { anota("no admite salida") }
        sesion.commitConfiguration(); cola.async { self.sesion.startRunning() }
    }
    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) {
        n += 1; guard n % 10 == 1, let p = CMSampleBufferGetImageBuffer(b) else { return }
        if n == 1 { anota("fotograma \(CVPixelBufferGetWidth(p))x\(CVPixelBufferGetHeight(p)) formato \(CVPixelBufferGetPixelFormatType(p))") }
        let r = VNDetectBarcodesRequest(); r.symbologies = [.pdf417, .aztec, .qr]
        #if targetEnvironment(simulator)
        if #available(iOS 17, *), let cpu = MLComputeDevice.allComputeDevices.first(where: { if case .cpu = $0 { true } else { false } }) { r.setComputeDevice(cpu, for: .main) }
        #endif
        do { try VNImageRequestHandler(cvPixelBuffer: p).perform([r])
            if let t = r.results?.first?.payloadStringValue { anota("LEIDO " + t) } else { DispatchQueue.main.async { self.texto = "nada (\(self.n))" } }
        } catch { anota("vision: \(error)") }
    }
}
