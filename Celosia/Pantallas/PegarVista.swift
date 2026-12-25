import CelosiaKit
import SwiftUI

/// P10 · Pegar el texto del código. Valida 300 ms después de la última pulsación.
struct PegarVista: View {
    let abrir: (BCBPDocumento) -> Void

    @State private var texto = ""
    @State private var estado = ValidacionPegado.vacio
    @FocusState private var enfocado: Bool
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Texto.t("pegar.titulo"))
                        .font(Tema.Letra.titulo)
                        .foregroundStyle(Tema.Tinte.tinta)
                        .accessibilityAddTraits(.isHeader)
                    HStack(alignment: .center, spacing: Tema.Hueco.s) {
                        Text(Texto.t("pegar.ayuda"))
                            .font(Tema.Letra.nota)
                            .foregroundStyle(Tema.Tinte.tinta2)
                        Spacer(minLength: 0)
                        PasteButton(payloadType: String.self) { textos in
                            Task { @MainActor in texto = textos.first ?? texto }
                        }
                        .labelStyle(.iconOnly)
                        .buttonBorderShape(.roundedRectangle(radius: Tema.Forma.radioControl))
                        .tint(Tema.Tinte.persiana)
                    }
                    .padding(.top, Tema.Hueco.xs)
                    campo.padding(.top, Tema.Hueco.m)
                    resultado.padding(.top, Tema.Hueco.s)
                }
                .padding(Tema.Hueco.l)
                .anchoDeContenido()
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                BarraConTeclado {
                    BotonPrincipal(titulo: Texto.t("pegar.decodificar")) {
                        if case .valido(let documento) = ValidacionPegado.validar(texto) { abrir(documento) }
                    }
                    .disabled(!esValido)
                    .accessibilityIdentifier(Identificadores.pegarSeguir)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Texto.t("comun.cancelar")) { cerrar() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Texto.t("comun.hecho")) { enfocado = false }
                }
            }
            .pantallaCelosia()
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

    private var esError: Bool {
        if case .error = estado { return true }
        return false
    }

    private var campo: some View {
        let forma = RoundedRectangle(cornerRadius: Tema.Forma.radioControl, style: .continuous)
        return TextField(Texto.t("pegar.marcador"), text: $texto, axis: .vertical)
            .font(Tema.Letra.bruto)
            .foregroundStyle(Tema.Tinte.tinta)
            .lineLimit(5...)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .focused($enfocado)
            .padding(Tema.Hueco.s)
            .frame(minHeight: 120, alignment: .topLeading)
            .background(Tema.Tinte.papelHundido, in: forma)
            .overlay {
                if esError {
                    forma.stroke(Tema.Tinte.riesgoAlto, lineWidth: 2)
                } else if enfocado {
                    forma.stroke(Estilo.persiana, lineWidth: 2)
                } else {
                    forma.stroke(Estilo.borde, lineWidth: Tema.Forma.contorno)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { enfocado = true }
            .accessibilityLabel(Texto.t("pegar.titulo"))
            .accessibilityIdentifier(Identificadores.pegarCampo)
    }

    @ViewBuilder private var resultado: some View {
        switch estado {
        case .vacio:
            EmptyView()
        case .valido(let documento):
            let tramos = documento.tramos.count
            Aviso(tipo: .correcto, texto: tramos == 1 ? Texto.t("pegar.valido.uno") : Texto.t("pegar.valido", tramos))
        case .error(let mensaje):
            Aviso(tipo: .error, texto: mensaje)
        }
    }
}

/// `ZonaInferior` que se esconde con el teclado abierto: si no, sube con él y tapa el campo.
struct BarraConTeclado<Contenido: View>: View {
    @ViewBuilder var contenido: Contenido
    @State private var tecladoAbierto = false

    var body: some View {
        VStack(spacing: 0) {
            if !tecladoAbierto {
                ZonaInferior { contenido }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            tecladoAbierto = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            tecladoAbierto = false
        }
    }
}
