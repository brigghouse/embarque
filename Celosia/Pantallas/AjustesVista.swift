import CelosiaKit
import SwiftUI

/// Ajustes.
struct AjustesVista: View {
    @Environment(Historial.self) private var historial
    @Environment(\.dismiss) private var cerrar
    @Environment(\.openURL) private var abrir
    @AppStorage(Ajustes.guardarAutomatico) private var guardarAutomatico = false
    @Environment(\.dynamicTypeSize) private var letra
    @AppStorage(Ajustes.calidadExportacion) private var calidad = CalidadExportacion.alta
    @State private var confirmando = false
    @State private var fallo = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    private var selectorCalidad: some View {
        Picker(Texto.t("ajustes.calidad"), selection: $calidad) {
            ForEach([CalidadExportacion.sinPerdida, .alta, .media], id: \.self) { opcion in
                Text(Texto.t("ajustes.calidad.\(opcion.rawValue)")).tag(opcion)
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(Texto.t("ajustes.guardarAuto"), isOn: $guardarAutomatico)
                } header: {
                    Text(Texto.t("historial.titulo"))
                } footer: {
                    Text(Texto.t("ajustes.guardarAuto.nota"))
                }

                Section {
                    // Con la letra más grande el valor elegido se cortaba: se enseñan las tres opciones.
                    if letra.isAccessibilitySize { selectorCalidad.pickerStyle(.inline).labelsHidden() } else { selectorCalidad }
                } header: {
                    Text(Texto.t("ajustes.exportacion"))
                }

                Section {
                    Button(Texto.t("ajustes.borrarDatos"), role: .destructive) { confirmando = true }
                        .accessibilityIdentifier(Identificadores.ajustesBorrarDatos)
                    if fallo {
                        Aviso(Texto.t("ajustes.borrarDatos.fallo"))
                    }
                } header: {
                    Text(Texto.t("ajustes.datos"))
                }

                Section {
                    NavigationLink(Texto.t("ajustes.limites")) { DocumentoVista(clave: "limites", parrafos: 6) }
                        .accessibilityIdentifier(Identificadores.ajustesLimites)
                    NavigationLink(Texto.t("ajustes.privacidad")) { DocumentoVista(clave: "privacidad", parrafos: 5) }
                        .accessibilityIdentifier(Identificadores.ajustesPrivacidad)
                    NavigationLink(Texto.t("ajustes.licencias")) { DocumentoVista(clave: "licencias", parrafos: 5) }
                        .accessibilityIdentifier(Identificadores.ajustesLicencias)
                    LabeledContent(Texto.t("ajustes.version"), value: version)
                } header: {
                    Text(Texto.t("ajustes.acerca"))
                } footer: {
                    Text(Texto.t("ajustes.noAfiliacion"))
                }

                Section {
                    enlaceWeb("privacidad", PaginasWeb.privacidad)
                    enlaceWeb("soporte", PaginasWeb.soporte)
                    enlaceWeb("codigo", PaginasWeb.codigo)
                } header: {
                    Text(Texto.t("ajustes.web"))
                }
            }
            .navigationTitle(Texto.t("inicio.ajustes"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Texto.t("comun.cerrar")) { cerrar() }
                        .accessibilityIdentifier(Identificadores.cerrar)
                }
            }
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
            Label(Texto.t("ajustes.web.\(clave)"), systemImage: "safari")
        }
        .accessibilityHint(Texto.t("ajustes.web.pista"))
        .accessibilityIdentifier("ajustes.web.\(clave)")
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
        List {
            ForEach(1...parrafos, id: \.self) { indice in
                Section(Texto.t("\(clave).\(indice).titulo")) {
                    Text(Texto.t("\(clave).\(indice).cuerpo"))
                }
            }
        }
        .headerProminence(.increased)
        .navigationTitle(Texto.t("ajustes.\(clave)"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
