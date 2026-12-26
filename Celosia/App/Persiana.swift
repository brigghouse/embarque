import UIKit

/// Baja una persiana sobre toda la app al perder el foco. Es una ventana propia, por encima de las
/// demás, para cubrir también las hojas, el escáner y las pantallas completas.
@MainActor
final class Persiana {
    static let compartida = Persiana()

    private(set) var ventana: UIWindow?
    private var observadores: [NSObjectProtocol] = []

    func vigilar() {
        guard observadores.isEmpty else { return }
        let centro = NotificationCenter.default
        observadores = [
            centro.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { Persiana.compartida.bajar() }
            },
            centro.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { Persiana.compartida.subir() }
            }
        ]
    }

    func bajar() {
        guard ventana == nil,
              let escena = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let controlador = UIViewController()
        controlador.view = PersianaVista(frame: escena.screen.bounds)
        let nueva = UIWindow(windowScene: escena)
        nueva.windowLevel = .alert + 1
        nueva.rootViewController = controlador
        nueva.isHidden = false
        ventana = nueva
    }

    func subir() {
        ventana?.isHidden = true
        ventana = nil
    }
}
