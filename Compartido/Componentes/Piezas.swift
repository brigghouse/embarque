import CelosiaKit
import SwiftUI

extension View {
    /// Barra con la acción principal de la pantalla. En iOS 26 flota sobre el contenido.
    @ViewBuilder
    func barraInferior<Contenido: View>(@ViewBuilder _ contenido: () -> Contenido) -> some View {
        let pila = VStack(spacing: 12) { contenido() }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            // Flota sobre el contenido: con la letra más grande taparía media pantalla.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .bottom, spacing: 0) { pila }
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) { pila.background(.bar) }
        }
    }

    /// Botón lleno. Uno por pantalla.
    @ViewBuilder
    func botonPrincipal() -> some View {
        if #available(iOS 26.0, *) {
            buttonStyle(.glassProminent).controlSize(.large).tint(.tinteBoton)
        } else {
            buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(.tinteBoton)
        }
    }

    @ViewBuilder
    func botonSecundario() -> some View {
        if #available(iOS 26.0, *) {
            buttonStyle(.glass).controlSize(.large)
        } else {
            buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large)
        }
    }
}

/// Texto de un botón a todo el ancho, con icono o con el indicador de carga del sistema.
struct EtiquetaAncha: View {
    let titulo: String
    var icono: String?
    var cargando = false

    var body: some View {
        HStack(spacing: 8) {
            if cargando {
                ProgressView()
            } else if let icono {
                Image(systemName: icono).accessibilityHidden(true)
            }
            Text(titulo)
        }
        .font(.headline)
        .frame(maxWidth: .infinity, minHeight: 28)
    }
}

/// Texto de un botón sin fondo. El alto va dentro: puesto por fuera del botón solo reserva hueco y no responde al dedo.
struct EtiquetaEnlace: View {
    let titulo: String

    var body: some View {
        Text(titulo)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
    }
}

/// Advertencia en una lista o sobre la barra inferior.
struct Aviso: View {
    let texto: String

    init(_ texto: String) { self.texto = texto }

    var body: some View {
        Label {
            Text(texto)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.expuesto)
        }
        .font(.subheadline)
    }
}

/// Un dato del código: nombre y valor, los códigos en monoespaciada.
struct FilaCampo: View {
    let campo: BCBPCampo
    /// En «Todos los datos» se dice de qué tramo es y si es de riesgo alto.
    var tramo: Int?
    var conRiesgo = false

    private var nombre: String {
        let nombre = Formato.nombre(item: campo.item)
        return tramo.map { Texto.t("campo.enTramo", nombre, $0) } ?? nombre
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(nombre)
            if let valor = Formato.valor(campo) {
                Text(valor).font(.subheadline.monospaced()).foregroundStyle(.secondary)
            } else {
                Text(Texto.t("campo.vacio")).font(.subheadline).foregroundStyle(.secondary)
            }
            if campo.estado == .parcial {
                Text(Texto.t("campo.incompleto")).font(.footnote).foregroundStyle(.secondary)
            }
            if conRiesgo, campo.riesgo == .alto, campo.estado != .vacio {
                Text(Formato.nombreRiesgo(campo.riesgo)).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiqueta)
        .accessibilityIdentifier("campo.\(campo.item)")
    }

    private var etiqueta: String {
        var partes = [nombre]
        if campo.estado == .vacio || campo.valorLimpio.isEmpty {
            partes.append(Texto.t("comun.sinDato"))
        } else {
            // Los códigos se deletrean; los textos largos y opacos, no.
            partes.append(campo.valorLimpio.count <= 16 ? Texto.deletreado(campo.valorLimpio) : campo.valorLimpio)
        }
        if campo.estado == .parcial { partes.append(Texto.t("campo.incompleto")) }
        partes.append(Formato.nombreRiesgo(campo.riesgo))
        return partes.joined(separator: ", ")
    }
}
