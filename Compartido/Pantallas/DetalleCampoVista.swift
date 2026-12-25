import CelosiaKit
import SwiftUI

/// P5 · Detalle de un campo: valor, posición en el código y qué puede hacer alguien con él.
struct DetalleCampoVista: View {
    let campo: BCBPCampo
    let documento: BCBPDocumento
    @Environment(\.dismiss) private var cerrar

    private var ficha: FichaCampo? { CatalogoCampos.ficha(de: campo) }
    private var nombre: String { ficha?.nombre.texto() ?? Formato.nombre(item: campo.item) }

    private var encabezado: String {
        var partes = [Formato.nombre(campo.seccion), Texto.t("detalle.item", campo.item)]
        if let tramo = campo.tramo, documento.tramos.count > 1 {
            partes.append(Texto.t("detalle.tramo", tramo))
        }
        return partes.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Rotulo(encabezado)
                    Text(nombre)
                        .font(Tema.Letra.titulo)
                        .foregroundStyle(Tema.Tinte.tinta)
                        .padding(.top, Tema.Hueco.xxs)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(Identificadores.detalleNombre)
                    SelloRiesgo(riesgo: campo.riesgo, vacio: campo.estado == .vacio)
                        .padding(.top, Tema.Hueco.xs)

                    if let valor = Formato.valor(campo) {
                        Text(valor)
                            .font(Tema.Letra.datoGrande)
                            .foregroundStyle(Tema.Tinte.tinta)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(Tema.Hueco.s)
                            .background(
                                Tema.Tinte.papelHundido,
                                in: RoundedRectangle(cornerRadius: Tema.Forma.radioControl, style: .continuous)
                            )
                            .padding(.top, Tema.Hueco.m)
                            .accessibilityLabel(valor.count <= 16 ? Texto.deletreado(valor) : valor)
                    } else {
                        Aviso(tipo: .informacion, texto: Texto.t("detalle.vacio"))
                            .padding(.top, Tema.Hueco.m)
                    }

                    TextoBruto(texto: documento.textoBruto, resaltado: campo.rango)
                        .padding(.top, Tema.Hueco.m)
                    Text(Texto.t(
                        "detalle.posicion",
                        campo.rango.lowerBound + 1, campo.rango.upperBound, documento.textoBruto.unicodeScalars.count
                    ))
                    .font(Tema.Letra.pie)
                    .foregroundStyle(Estilo.tinta3)
                    .padding(.top, Tema.Hueco.xxs)
                    .accessibilityHidden(true)

                    if let ficha {
                        bloque("detalle.queEs", ficha.explicacion.texto(), id: Identificadores.detalleQueEs)
                        bloque("detalle.quePuedeHacer", ficha.queHacen.texto(), id: Identificadores.detalleRiesgo)
                        bloque("detalle.consejo", ficha.consejo.texto(), id: Identificadores.detalleConsejo)
                    }
                }
                .padding(Tema.Hueco.l)
                .anchoDeContenido()
            }
            .pantallaCelosia()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Texto.t("comun.cerrar")) { cerrar() }
                        .accessibilityIdentifier(Identificadores.cerrar)
                }
            }
        }
    }

    private func bloque(_ clave: String, _ texto: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: Tema.Hueco.xxs) {
            Rotulo(Texto.t(clave))
                .accessibilityAddTraits(.isHeader)
            Text(texto)
                .font(Tema.Letra.cuerpo)
                .foregroundStyle(Tema.Tinte.tinta)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Tema.Hueco.l)
    }
}
