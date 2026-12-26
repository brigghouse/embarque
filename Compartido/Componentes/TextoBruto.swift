import SwiftUI

/// El texto del código tal cual, en filas numeradas. Los espacios (que cuentan) se pintan como
/// «·» y el rango de un campo se resalta con fondo y subrayado.
struct TextoBruto: View {
    let texto: String
    var resaltado: Range<Int>?
    @Environment(\.dynamicTypeSize) private var tamano

    private var porFila: Int { tamano.isAccessibilitySize ? 12 : tamano >= .xxLarge ? 20 : 30 }

    private struct Fila: Identifiable {
        let id: Int
        let contenido: AttributedString
    }

    private var filas: [Fila] {
        // Las posiciones del decodificador se cuentan en escalares Unicode.
        let escalares = Array(texto.unicodeScalars)
        var filas: [Fila] = []
        var inicio = 0
        while inicio < escalares.count {
            let fin = min(inicio + porFila, escalares.count)
            var contenido = AttributedString()
            for posicion in inicio..<fin {
                let escalar = escalares[posicion]
                let espacio = escalar == " "
                var trozo = AttributedString(espacio ? "·" : String(Character(escalar)))
                trozo.foregroundColor = espacio ? Color.secondary : Color.primary
                if let resaltado, resaltado.contains(posicion) {
                    trozo.backgroundColor = Color.expuesto.opacity(0.3)
                    trozo.underlineStyle = Text.LineStyle(pattern: .solid, color: Color.expuesto)
                }
                contenido.append(trozo)
            }
            filas.append(Fila(id: inicio, contenido: contenido))
            inicio = fin
        }
        return filas
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(filas) { fila in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(verbatim: String(format: "%03d", fila.id + 1))
                        .foregroundStyle(.secondary)
                    Text(fila.contenido)
                }
                .font(.footnote.monospaced())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiqueta)
        .accessibilityIdentifier("textoBruto")
    }

    private var etiqueta: String {
        let total = texto.unicodeScalars.count
        if let resaltado {
            return Texto.t("detalle.posicion", resaltado.lowerBound + 1, resaltado.upperBound, total)
        }
        return Texto.t("bruto.a11y", total)
    }
}
