import SwiftUI

/// Resguardo de papel: el contenedor base de la app. Sin sombra ni borde.
struct Resguardo<Contenido: View>: View {
    private let relleno: CGFloat
    private let contenido: Contenido
    @Environment(\.colorSchemeContrast) private var contraste

    init(relleno: CGFloat = Tema.Hueco.m, @ViewBuilder contenido: () -> Contenido) {
        self.relleno = relleno
        self.contenido = contenido()
    }

    var body: some View {
        contenido
            .padding(relleno)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tema.Tinte.papel)
            .clipShape(SiluetaResguardo())
            .overlay {
                if contraste == .increased {
                    SiluetaResguardo().stroke(Tema.Tinte.borde, lineWidth: 1)
                }
            }
    }
}

/// Resguardo con cabecera y matriz separadas por el perforado, con una muesca a cada lado.
struct ResguardoPartido<Cabecera: View, Matriz: View>: View {
    private let cabecera: Cabecera
    private let matriz: Matriz
    @State private var altoCabecera: CGFloat = 0
    @Environment(\.colorSchemeContrast) private var contraste

    init(@ViewBuilder cabecera: () -> Cabecera, @ViewBuilder matriz: () -> Matriz) {
        self.cabecera = cabecera()
        self.matriz = matriz()
    }

    private var silueta: SiluetaResguardo {
        SiluetaResguardo(corte: altoCabecera > 0 ? altoCabecera + Perforado.alto / 2 : nil)
    }

    var body: some View {
        VStack(spacing: 0) {
            cabecera
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { alto in
                    altoCabecera = alto
                }
            Perforado()
            matriz
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Tema.Tinte.papel)
        .clipShape(silueta)
        .overlay {
            if contraste == .increased {
                silueta.stroke(Tema.Tinte.borde, lineWidth: 1)
            }
        }
    }
}

/// Línea de puntos del perforado, de muesca a muesca. Decorativa.
struct Perforado: View {
    static let alto: CGFloat = Tema.Forma.puntoPerforado

    var body: some View {
        PuntosPerforado()
            .fill(Estilo.filete)
            .frame(height: Self.alto)
            .padding(.horizontal, Tema.Forma.muesca + Tema.Hueco.xxs)
            .accessibilityHidden(true)
    }
}

struct PuntosPerforado: Shape {
    func path(in rect: CGRect) -> Path {
        var trazo = Path()
        let diametro = Tema.Forma.puntoPerforado
        var x = rect.minX
        while x + diametro <= rect.maxX {
            trazo.addEllipse(in: CGRect(x: x, y: rect.midY - diametro / 2, width: diametro, height: diametro))
            x += Tema.Forma.pasoPerforado
        }
        return trazo
    }
}

/// Rótulo pequeño arriba y dato en monoespaciada debajo. Un solo elemento para VoiceOver.
struct RotuloDato: View {
    let rotulo: String
    let valor: String?
    var fuente: Font = Tema.Letra.dato
    /// Los códigos (localizador, aeropuerto, asiento) se leen letra a letra.
    var deletrear = false
    var nota: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Rotulo(rotulo)
            if let valor {
                Text(valor).font(fuente).foregroundStyle(Tema.Tinte.tinta)
            } else {
                Text(verbatim: "—").font(fuente).foregroundStyle(Estilo.tinta3)
            }
            if let nota {
                Text(nota).font(Tema.Letra.pie).foregroundStyle(Estilo.tinta3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiqueta)
    }

    private var etiqueta: String {
        var partes = [rotulo]
        if let valor {
            partes.append(deletrear ? Texto.deletreado(valor) : valor)
        } else {
            partes.append(Texto.t("comun.sinDato"))
        }
        if let nota { partes.append(nota) }
        return partes.joined(separator: ", ")
    }
}
