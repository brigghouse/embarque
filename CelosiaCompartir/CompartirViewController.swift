import SwiftUI
import UIKit

/// Esqueleto de la extensión de compartir (P11). Todavía no lee lo compartido: solo muestra
/// un aviso y un botón para cerrar. La lógica llega con la tarea T12.
final class CompartirViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let anfitrion = UIHostingController(rootView: CompartirVista { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        })
        addChild(anfitrion)
        anfitrion.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(anfitrion.view)
        NSLayoutConstraint.activate([
            anfitrion.view.topAnchor.constraint(equalTo: view.topAnchor),
            anfitrion.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            anfitrion.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            anfitrion.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        anfitrion.didMove(toParent: self)
    }
}

struct CompartirVista: View {
    let cerrar: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("compartir.titulo")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text("compartir.pendiente")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("compartir.cerrar", action: cerrar)
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}
