import CelosiaKit
import SwiftUI
import UIKit

/// Extensión de compartir: recibe una imagen o un PDF, enseña lo que lleva y deja taparlo.
/// No guarda nada en el historial ni comparte contenedor con la app.
final class CompartirViewController: UIViewController {
    /// Las extensiones tienen poca memoria: la imagen se reduce al abrirla. Con 2016 (la cuarta parte de
    /// una foto de 48 MP) el descodificador de JPEG no llega a crear la imagen grande.
    private static let ladoMaximo = 2016

    private let lectura = Lectura()

    override func viewDidLoad() {
        super.viewDidLoad()
        // Restos de una exportación que el sistema cerró a medias.
        Publicador.borrarTemporales()
        let anfitrion = UIHostingController(rootView: CompartirVista(lectura: lectura) { [weak self] in
            Publicador.borrarTemporales()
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

        let centro = NotificationCenter.default
        centro.addObserver(self, selector: #selector(correrPersiana), name: .NSExtensionHostWillResignActive, object: nil)
        centro.addObserver(self, selector: #selector(subirPersiana), name: .NSExtensionHostDidBecomeActive, object: nil)

        let elementos = (extensionContext?.inputItems ?? []).compactMap { $0 as? NSExtensionItem }
        let proveedores = Proveedores(lista: elementos.flatMap { $0.attachments ?? [] })
        Task {
            await lectura.analizar(ladoMaximo: Self.ladoMaximo) {
                try await ExtractorCompartido.datos(de: proveedores.lista)
            }
        }
    }

    /// Como en la app: la tarjeta no debe salir en el conmutador de apps.
    private var persiana: UIView?

    @objc private func correrPersiana() {
        guard persiana == nil else { return }
        let tapa = PersianaVista(frame: view.bounds)
        view.addSubview(tapa)
        persiana = tapa
        // Una hoja abierta (el detalle de un campo) queda por encima de esta vista.
        presentedViewController?.view.isHidden = true
        children.first?.presentedViewController?.view.isHidden = true
    }

    @objc private func subirPersiana() {
        persiana?.removeFromSuperview()
        persiana = nil
        presentedViewController?.view.isHidden = false
        children.first?.presentedViewController?.view.isHidden = false
    }
}

/// `NSItemProvider` se puede usar desde cualquier hilo, pero no está marcado como `Sendable`.
private struct Proveedores: @unchecked Sendable {
    let lista: [NSItemProvider]
}

struct CompartirVista: View {
    let lectura: Lectura
    let cerrar: () -> Void

    @State private var trabajo: TrabajoTapado?

    var body: some View {
        NavigationStack {
            Group {
                if let analisis = lectura.analisis, let documento = analisis.documento {
                    List { ResumenTarjeta(documento: documento, analisis: analisis) }
                        .modifier(BotonTapar(analisis: analisis, trabajo: $trabajo))
                } else {
                    LecturaVista(lectura: lectura, tapar: { trabajo = TrabajoTapado($0) }, cerrar: cerrar)
                }
            }
            .navigationTitle(Texto.t("ext.titulo"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Texto.t("comun.cancelar"), action: cerrar)
                        .accessibilityIdentifier("ext.cancelar")
                }
            }
            .navigationDestination(item: $trabajo) { trabajo in
                EditorVista(trabajo: trabajo, alTerminar: cerrar)
            }
        }
        .tint(.tinte)
    }
}
