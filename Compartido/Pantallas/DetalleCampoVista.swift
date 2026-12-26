import CelosiaKit
import SwiftUI

/// Un dato: su valor, dónde se lee en la foto y qué puede hacer alguien con él.
struct DetalleCampoVista: View {
    let campo: BCBPCampo
    let documento: BCBPDocumento
    let analisis: AnalisisTarjeta?

    private var ficha: FichaCampo? { CatalogoCampos.ficha(de: campo) }

    var body: some View {
        let sitio = campo.estado == .vacio ? nil : analisis.flatMap {
            Exposicion.sitio(de: campo.item, zonas: $0.zonas, lectura: $0.lectura)
        }
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    if let valor = Formato.valor(campo) {
                        Text(valor)
                            .font(.title2.monospaced().weight(.semibold))
                            .textSelection(.enabled)
                            .accessibilityLabel(valor.count <= 16 ? Texto.deletreado(valor) : valor)
                    } else {
                        Text(Texto.t("detalle.vacio"))
                    }
                    Text(Formato.nombreRiesgo(campo.riesgo)).font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .accessibilityIdentifier(Identificadores.detalleNombre)
                if let analisis, let sitio {
                    RecorteFoto(imagen: analisis.imagen, rect: sitio.rect)
                        .listRowInsets(EdgeInsets())
                        .accessibilityLabel(Texto.t(sitio.impreso ? "detalle.impreso" : "detalle.soloCodigo"))
                }
            } footer: {
                if let sitio { Text(Texto.t(sitio.impreso ? "detalle.impreso" : "detalle.soloCodigo")) }
            }
            if let ficha {
                bloque("detalle.queEs", ficha.explicacion.texto(), id: Identificadores.detalleQueEs)
                bloque("detalle.quePuedeHacer", ficha.queHacen.texto(), id: Identificadores.detalleRiesgo)
                bloque("detalle.consejo", ficha.consejo.texto(), id: Identificadores.detalleConsejo)
            }
            Section {
                TextoBruto(texto: documento.textoBruto, resaltado: campo.rango)
            } header: {
                Text(Texto.t("detalle.enElCodigo"))
            } footer: {
                Text(Texto.t(
                    "detalle.posicion",
                    campo.rango.lowerBound + 1, campo.rango.upperBound, documento.textoBruto.unicodeScalars.count
                ))
                .accessibilityHidden(true)
            }
        }
        .headerProminence(.increased)
        .navigationTitle(Formato.nombre(item: campo.item))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bloque(_ clave: String, _ texto: String, id: String) -> some View {
        Section(Texto.t(clave)) {
            Text(texto).accessibilityIdentifier(id)
        }
    }
}

/// El trozo de la foto donde está un dato, con algo de lo que lo rodea.
private struct RecorteFoto: View {
    private let recorte: CGImage?
    /// El dato dentro del recorte, de 0 a 1.
    private let marca: CGRect

    init(imagen: ImagenTarjeta, rect: CGRect) {
        let ancho = CGFloat(imagen.ancho), alto = CGFloat(imagen.alto)
        let dato = CGRect(x: rect.minX * ancho, y: rect.minY * alto, width: rect.width * ancho, height: rect.height * alto)
        // Proporción de 5:2, con el dato centrado y sin salirse de la imagen.
        let lado = min(max(dato.width * 1.6, dato.height * 5, 300), ancho)
        let tamano = CGSize(width: lado, height: min(max(lado * 0.4, dato.height * 1.2), alto))
        let zona = CGRect(
            x: min(max(dato.midX - tamano.width / 2, 0), ancho - tamano.width),
            y: min(max(dato.midY - tamano.height / 2, 0), alto - tamano.height),
            width: tamano.width, height: tamano.height
        ).integral
        recorte = imagen.cgImage.cropping(to: zona)
        marca = CGRect(
            x: (dato.minX - zona.minX) / zona.width, y: (dato.minY - zona.minY) / zona.height,
            width: dato.width / zona.width, height: dato.height / zona.height
        )
    }

    var body: some View {
        if let recorte {
            Image(decorative: recorte, scale: 1)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .overlay { GeometryReader { MarcaExpuesta(rect: marca, en: $0.size) } }
                .accessibilityElement()
                .accessibilityAddTraits(.isImage)
        }
    }
}
