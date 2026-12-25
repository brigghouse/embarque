import SwiftUI

/// Colores que cambian con «Aumentar contraste» (DISENO.md, sección 4).
struct TintaTerciaria: ShapeStyle {
    func resolve(in entorno: EnvironmentValues) -> Color {
        entorno.colorSchemeContrast == .increased ? Tema.Tinte.tinta2 : Tema.Tinte.tinta3
    }
}

struct ContornoControl: ShapeStyle {
    func resolve(in entorno: EnvironmentValues) -> Color {
        entorno.colorSchemeContrast == .increased ? Tema.Tinte.tinta2 : Tema.Tinte.borde
    }
}

struct LineaFilete: ShapeStyle {
    func resolve(in entorno: EnvironmentValues) -> Color {
        entorno.colorSchemeContrast == .increased ? Tema.Tinte.borde : Tema.Tinte.filete
    }
}

struct VerdePersiana: ShapeStyle {
    func resolve(in entorno: EnvironmentValues) -> Color {
        guard entorno.colorSchemeContrast == .increased else { return Tema.Tinte.persiana }
        return entorno.colorScheme == .dark
            ? Color(red: 0xA9 / 255.0, green: 0xE3 / 255.0, blue: 0xC8 / 255.0)
            : Color(red: 0x12 / 255.0, green: 0x43 / 255.0, blue: 0x34 / 255.0)
    }
}

enum Estilo {
    static let tinta3 = TintaTerciaria()
    static let borde = ContornoControl()
    static let filete = LineaFilete()
    static let persiana = VerdePersiana()
    /// Contorno exterior de todo trazo `luz` sobre la imagen.
    static let negro = Color(red: 0x0B / 255.0, green: 0x0B / 255.0, blue: 0x0B / 255.0)
}

/// Rótulo diminuto en mayúsculas condensadas («LOCALIZADOR»).
struct Rotulo: View {
    private let texto: String
    private let color: Color?

    init(_ texto: String, color: Color? = nil) {
        self.texto = texto
        self.color = color
    }

    var body: some View {
        Text(texto)
            .font(Tema.Letra.rotulo)
            .textCase(.uppercase)
            .tracking(0.8)
            .foregroundStyle(color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(Estilo.tinta3))
    }
}

/// Línea de 1 pt entre filas, con sangría.
struct Filete: View {
    var sangria: CGFloat = Tema.Hueco.m

    var body: some View {
        Rectangle()
            .fill(Estilo.filete)
            .frame(height: Tema.Forma.filete)
            .padding(.leading, sangria)
            .accessibilityHidden(true)
    }
}

/// Un rombo de 12 pt: relleno (dato expuesto) o en contorno (presente pero menor).
struct RomboMarca: View {
    let relleno: Bool
    let color: Color
    var lado: CGFloat = Tema.Forma.rombo

    var body: some View {
        Group {
            if relleno {
                Rombo().fill(color)
            } else {
                Rombo().stroke(color, lineWidth: Tema.Forma.contorno).padding(Tema.Forma.contorno / 2)
            }
        }
        .frame(width: lado, height: lado)
        .accessibilityHidden(true)
    }
}

/// Fondo de fila pulsada.
struct EstiloFila: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Tema.Tinte.papelHundido : Color.clear)
    }
}

/// «Zona inferior fija»: fondo mostrador, filete arriba y relleno 16/20.
struct ZonaInferior<Contenido: View>: View {
    private let contenido: Contenido

    init(@ViewBuilder contenido: () -> Contenido) {
        self.contenido = contenido()
    }

    var body: some View {
        VStack(spacing: Tema.Hueco.s) {
            contenido
        }
        .padding(.vertical, Tema.Hueco.m)
        .padding(.horizontal, Tema.Hueco.l)
        .frame(maxWidth: .infinity)
        .background(Tema.Tinte.mostrador)
        .overlay(alignment: .top) {
            Rectangle().fill(Estilo.filete).frame(height: Tema.Forma.filete).accessibilityHidden(true)
        }
    }
}

extension View {
    /// Fondo y barra de navegación de todas las pantallas: mostrador, sin material.
    func pantallaCelosia() -> some View {
        background(Tema.Tinte.mostrador.ignoresSafeArea())
            .toolbarBackground(Tema.Tinte.mostrador, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .tint(Tema.Tinte.persiana)
    }

    /// Ancho máximo de contenido: 560 pt, centrado.
    func anchoDeContenido() -> some View {
        frame(maxWidth: 560).frame(maxWidth: .infinity)
    }
}
