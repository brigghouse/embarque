import CelosiaKit
import SwiftUI

/// Pegar el texto del código. Valida 300 ms después de la última pulsación.
struct PegarVista: View {
    let abrir: (BCBPDocumento) -> Void

    @State private var texto = ""
    @State private var estado = ValidacionPegado.vacio
    @FocusState private var enfocado: Bool
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(Texto.t("pegar.marcador"), text: $texto, axis: .vertical)
                        .font(.body.monospaced())
                        .lineLimit(5...)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .focused($enfocado)
                        .accessibilityLabel(Texto.t("pegar.titulo"))
                        .accessibilityIdentifier(Identificadores.pegarCampo)
                    PasteButton(payloadType: String.self) { textos in
                        Task { @MainActor in texto = textos.first ?? texto }
                    }
                    .buttonBorderShape(.capsule)
                } footer: {
                    pie
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Texto.t("pegar.titulo"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Texto.t("comun.cancelar")) { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Texto.t("pegar.leer")) {
                        if case .valido(let documento) = ValidacionPegado.validar(texto) { abrir(documento) }
                    }
                    .disabled(!esValido)
                    .accessibilityIdentifier(Identificadores.pegarSeguir)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Texto.t("comun.hecho")) { enfocado = false }
                }
            }
        }
        .task(id: texto) {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            estado = ValidacionPegado.validar(texto)
        }
    }

    private var esValido: Bool {
        if case .valido = estado { return true }
        return false
    }

    @ViewBuilder private var pie: some View {
        switch estado {
        case .vacio:
            Text(Texto.t("pegar.ayuda"))
        case .valido(let documento):
            let tramos = documento.tramos.count
            Label {
                Text(tramos == 1 ? Texto.t("pegar.valido.uno") : Texto.t("pegar.valido", tramos))
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
        case .error(let mensaje):
            Aviso(mensaje)
        }
    }
}
