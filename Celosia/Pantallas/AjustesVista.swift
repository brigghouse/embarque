import CelosiaKit
import SwiftUI

/// P9 · Ajustes.
struct AjustesVista: View {
    @Environment(Historial.self) private var historial
    @Environment(\.dismiss) private var cerrar
    @Environment(\.openURL) private var abrir
    @AppStorage(Ajustes.guardarAutomatico) private var guardarAutomatico = false
    @AppStorage(Ajustes.calidadExportacion) private var calidad = CalidadExportacion.alta
    @State private var confirmando = false
    @State private var fallo = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(Texto.t("ajustes.guardarAuto"), isOn: $guardarAutomatico)
                } header: {
                    Rotulo(Texto.t("historial.titulo"))
                } footer: {
                    pie(Texto.t("ajustes.guardarAuto.nota"))
                }
                .listRowBackground(Tema.Tinte.papel)

                Section {
                    Picker(Texto.t("ajustes.calidad"), selection: $calidad) {
                        ForEach([CalidadExportacion.sinPerdida, .alta, .media], id: \.self) { opcion in
                            Text(Texto.t("ajustes.calidad.\(opcion.rawValue)")).tag(opcion)
                        }
                    }
                } header: {
                    Rotulo(Texto.t("ajustes.exportacion"))
                }
                .listRowBackground(Tema.Tinte.papel)

                Section {
                    Button(Texto.t("ajustes.borrarDatos")) { confirmando = true }
                        .foregroundStyle(Tema.Tinte.riesgoAlto)
                        .accessibilityIdentifier(Identificadores.ajustesBorrarDatos)
                    if fallo {
                        Text(Texto.t("ajustes.borrarDatos.fallo"))
                            .font(Tema.Letra.nota)
                            .foregroundStyle(Tema.Tinte.riesgoAlto)
                    }
                } header: {
                    Rotulo(Texto.t("ajustes.datos"))
                }
                .listRowBackground(Tema.Tinte.papel)

                Section {
                    NavigationLink(Texto.t("ajustes.limites")) { DocumentoVista(clave: "limites", parrafos: 6) }
                        .accessibilityIdentifier(Identificadores.ajustesLimites)
                    NavigationLink(Texto.t("ajustes.privacidad")) { DocumentoVista(clave: "privacidad", parrafos: 5) }
                        .accessibilityIdentifier(Identificadores.ajustesPrivacidad)
                    NavigationLink(Texto.t("ajustes.licencias")) { DocumentoVista(clave: "licencias", parrafos: 4) }
                        .accessibilityIdentifier(Identificadores.ajustesLicencias)
                    Text(Texto.t("ajustes.version", version)).foregroundStyle(Tema.Tinte.tinta2)
                } header: {
                    Rotulo(Texto.t("ajustes.acerca"))
                } footer: {
                    pie(Texto.t("ajustes.noAfiliacion"))
                }
                .listRowBackground(Tema.Tinte.papel)

                Section {
                    enlaceWeb("privacidad", PaginasWeb.privacidad)
                    enlaceWeb("soporte", PaginasWeb.soporte)
                    enlaceWeb("codigo", PaginasWeb.codigo)
                } header: {
                    Rotulo(Texto.t("ajustes.web"))
                }
                .listRowBackground(Tema.Tinte.papel)
            }
            .foregroundStyle(Tema.Tinte.tinta)
            .scrollContentBackground(.hidden)
            .navigationTitle(Texto.t("inicio.ajustes"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Texto.t("comun.cerrar")) { cerrar() }
                        .accessibilityIdentifier(Identificadores.cerrar)
                }
            }
            .pantallaCelosia()
        }
        .presentationDragIndicator(.visible)
        .alert(Texto.t("ajustes.borrarDatos"), isPresented: $confirmando) {
            Button(Texto.t("comun.cancelar"), role: .cancel) {}
            Button(Texto.t("ajustes.borrarDatos"), role: .destructive, action: borrar)
        } message: {
            Text(Texto.t("ajustes.borrarDatos.confirmar"))
        }
    }

    private func enlaceWeb(_ clave: String, _ direccion: String) -> some View {
        Button {
            if let url = URL(string: direccion) { abrir(url) }
        } label: {
            Label(Texto.t("ajustes.web.\(clave)"), systemImage: "arrow.up.right")
        }
        .accessibilityHint(Texto.t("ajustes.web.pista"))
        .accessibilityIdentifier("ajustes.web.\(clave)")
    }

    private func pie(_ texto: String) -> some View {
        Text(texto).font(Tema.Letra.pie).foregroundStyle(Estilo.tinta3)
    }

    private func borrar() {
        // Si el historial no se puede borrar, se dice: no se finge que la app ha quedado limpia.
        guard historial.borrarTodo() else {
            fallo = true
            return
        }
        Publicador.borrarTemporales()
        cerrar()
        Ajustes.borrarTodo()
    }
}

/// Páginas públicas de la app (carpeta `docs/`, servida por GitHub Pages). App Review exige que la política
/// de privacidad se pueda abrir desde la app (directriz 5.1.1).
enum PaginasWeb {
    private static let base = "https://brigghouse.github.io/embarque/"

    static let privacidad = base + (Texto.idioma == "es" ? "privacidad.html" : "privacy.html")
    static let soporte = base + (Texto.idioma == "es" ? "soporte.html" : "soporte.html#en")
    static let codigo = "https://github.com/brigghouse/embarque"
}

/// Texto largo de «Lo que Celosía no detecta», «Privacidad» y «Licencias»: pares de título y párrafo del catálogo.
struct DocumentoVista: View {
    let clave: String
    let parrafos: Int

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tema.Hueco.l) {
                ForEach(1...parrafos, id: \.self) { indice in
                    VStack(alignment: .leading, spacing: Tema.Hueco.xxs) {
                        Text(Texto.t("\(clave).\(indice).titulo"))
                            .font(Tema.Letra.titulo)
                            .foregroundStyle(Tema.Tinte.tinta)
                            .accessibilityAddTraits(.isHeader)
                        Text(Texto.t("\(clave).\(indice).cuerpo"))
                            .font(Tema.Letra.cuerpo)
                            .foregroundStyle(Tema.Tinte.tinta2)
                    }
                }
            }
            .padding(Tema.Hueco.l)
            .anchoDeContenido()
        }
        .navigationTitle(Texto.t("ajustes.\(clave)"))
        .navigationBarTitleDisplayMode(.inline)
        .pantallaCelosia()
    }
}
