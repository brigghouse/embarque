import UIKit

/// Lo que se ve en lugar de la tarjeta cuando la app deja de estar activa. Lisa y opaca: iOS guarda
/// en disco una captura de la pantalla para el conmutador de apps.
final class PersianaVista: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(named: "mostrador") ?? .systemBackground
        isOpaque = true
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("sin storyboard") }
}
