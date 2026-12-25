import SwiftUI

struct EstiloBotonPrincipal: ButtonStyle {
    @Environment(\.isEnabled) private var activo

    func makeBody(configuration: Configuration) -> some View {
        let forma = RoundedRectangle(cornerRadius: Tema.Forma.radioControl, style: .continuous)
        configuration.label
            .font(Tema.Letra.subtitulo)
            .multilineTextAlignment(.center)
            .foregroundStyle(activo ? Tema.Tinte.sobrePersiana : Tema.Tinte.tinta2)
            .padding(.horizontal, Tema.Hueco.m)
            .padding(.vertical, Tema.Hueco.xs)
            .frame(maxWidth: .infinity, minHeight: Tema.Forma.altoBoton)
            .background(activo ? AnyShapeStyle(Estilo.persiana) : AnyShapeStyle(Tema.Tinte.papelHundido), in: forma)
            .overlay {
                if !activo { forma.stroke(Estilo.borde, lineWidth: 1) }
            }
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(Rectangle())
    }
}

struct EstiloBotonSecundario: ButtonStyle {
    @Environment(\.isEnabled) private var activo

    func makeBody(configuration: Configuration) -> some View {
        let forma = RoundedRectangle(cornerRadius: Tema.Forma.radioControl, style: .continuous)
        configuration.label
            .font(Tema.Letra.subtitulo)
            .multilineTextAlignment(.center)
            .foregroundStyle(activo ? Tema.Tinte.tinta : Tema.Tinte.tinta2)
            .padding(.horizontal, Tema.Hueco.m)
            .padding(.vertical, Tema.Hueco.xs)
            .frame(maxWidth: .infinity, minHeight: Tema.Forma.altoBoton)
            .background(configuration.isPressed || !activo ? Tema.Tinte.papelHundido : Color.clear, in: forma)
            .overlay { forma.stroke(Estilo.borde, lineWidth: Tema.Forma.contorno) }
            .contentShape(Rectangle())
    }
}

struct EstiloBotonTexto: ButtonStyle {
    var destructivo = false
    @Environment(\.isEnabled) private var activo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Tema.Letra.subtitulo)
            .foregroundStyle(
                !activo ? AnyShapeStyle(Tema.Tinte.tinta2)
                    : destructivo ? AnyShapeStyle(Tema.Tinte.riesgoAlto) : AnyShapeStyle(Estilo.persiana)
            )
            .frame(minHeight: Tema.Forma.toque)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

/// Botón principal verde persiana. Uno por pantalla como máximo.
struct BotonPrincipal: View {
    let titulo: String
    var icono: String?
    /// Muestra los rombos de carga en línea y no deja pulsar.
    var cargando = false
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            if cargando {
                Cargando(texto: titulo, enLinea: true)
            } else {
                EtiquetaBoton(titulo: titulo, icono: icono)
            }
        }
        .buttonStyle(EstiloBotonPrincipal())
        .disabled(cargando)
    }
}

struct BotonSecundario: View {
    let titulo: String
    var icono: String?
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            EtiquetaBoton(titulo: titulo, icono: icono)
        }
        .buttonStyle(EstiloBotonSecundario())
    }
}

struct BotonTexto: View {
    let titulo: String
    var destructivo = false
    let accion: () -> Void

    var body: some View {
        Button(titulo, action: accion)
            .buttonStyle(EstiloBotonTexto(destructivo: destructivo))
    }
}

struct EtiquetaBoton: View {
    let titulo: String
    var icono: String?

    var body: some View {
        HStack(spacing: Tema.Hueco.xs) {
            if let icono {
                Image(systemName: icono)
                    .font(.system(size: 20, weight: .semibold))
                    .accessibilityHidden(true)
            }
            Text(titulo)
        }
    }
}

/// Fila de acción de Inicio: icono, título, subtítulo y flecha. Es solo el contenido: quien la
/// usa la mete en un `Button`, un `PhotosPicker` o lo que toque.
struct FilaAccion: View {
    let icono: String
    let titulo: String
    let subtitulo: String
    /// La acción principal va más alta, con el icono mayor y el título en `titulo`.
    var destacada = false
    var activa = true

    var body: some View {
        HStack(alignment: .center, spacing: Tema.Hueco.s) {
            Image(systemName: icono)
                .font(.system(size: destacada ? 28 : 24, weight: .semibold))
                .foregroundStyle(activa ? AnyShapeStyle(Tema.Tinte.tinta) : AnyShapeStyle(Estilo.tinta3))
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                    .font(destacada ? Tema.Letra.titulo : Tema.Letra.subtitulo)
                    .foregroundStyle(activa ? AnyShapeStyle(Tema.Tinte.tinta) : AnyShapeStyle(Estilo.tinta3))
                Text(subtitulo)
                    .font(Tema.Letra.nota)
                    .foregroundStyle(Tema.Tinte.tinta2)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: Tema.Hueco.xs)
            if activa {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Estilo.tinta3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Tema.Hueco.m)
        .padding(.vertical, Tema.Hueco.s)
        .frame(maxWidth: .infinity, minHeight: destacada ? 80 : 64, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Aviso en línea. El icono cambia de forma con el tipo: no depende del color.
struct Aviso: View {
    enum Tipo {
        case informacion, correcto, aviso, error

        var icono: String {
            switch self {
            case .informacion: return "info.circle"
            case .correcto: return "checkmark.circle.fill"
            case .aviso: return "exclamationmark.triangle.fill"
            case .error: return "xmark.octagon.fill"
            }
        }

        var fondo: Color {
            switch self {
            case .informacion: return Tema.Tinte.papelHundido
            case .correcto: return Tema.Tinte.persianaSuave
            case .aviso: return Tema.Tinte.riesgoMedioSuave
            case .error: return Tema.Tinte.riesgoAltoSuave
            }
        }

        var colorIcono: Color {
            switch self {
            case .informacion: return Tema.Tinte.tinta2
            case .correcto: return Tema.Tinte.persiana
            case .aviso: return Tema.Tinte.riesgoMedio
            case .error: return Tema.Tinte.riesgoAlto
            }
        }
    }

    let tipo: Tipo
    let texto: String
    var tituloAccion: String?
    var accion: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: Tema.Hueco.s) {
            Image(systemName: tipo.icono)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tipo.colorIcono)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(texto)
                    .font(Tema.Letra.nota)
                    .foregroundStyle(Tema.Tinte.tinta)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let tituloAccion, let accion {
                    BotonTexto(titulo: tituloAccion, accion: accion)
                }
            }
        }
        .padding(.vertical, Tema.Hueco.s)
        .padding(.horizontal, Tema.Hueco.m)
        .background(tipo.fondo, in: RoundedRectangle(cornerRadius: Tema.Forma.radioControl, style: .continuous))
    }
}

/// Selector de tramo de P4: «1 · MAD–LPA».
struct ChipTramo: View {
    let titulos: [String]
    @Binding var seleccion: Int

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Tema.Hueco.xs) {
                ForEach(Array(titulos.enumerated()), id: \.offset) { indice, titulo in
                    let elegido = indice == seleccion
                    Button {
                        withAnimation(Tema.Movimiento.muelle) { seleccion = indice }
                    } label: {
                        Text(titulo)
                            .font(Tema.Letra.dato)
                            .foregroundStyle(elegido ? Tema.Tinte.sobreTinta : Tema.Tinte.tinta)
                            .padding(.horizontal, Tema.Hueco.s)
                            .frame(minHeight: Tema.Forma.toque)
                            .background(
                                elegido ? Tema.Tinte.tinta : Color.clear,
                                in: RoundedRectangle(cornerRadius: Tema.Forma.radioChip)
                            )
                            .overlay {
                                if !elegido {
                                    RoundedRectangle(cornerRadius: Tema.Forma.radioChip)
                                        .stroke(Estilo.borde, lineWidth: Tema.Forma.contorno)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(elegido ? .isSelected : [])
                    .accessibilityIdentifier("tramo.\(indice + 1)")
                }
            }
            .padding(.horizontal, Tema.Hueco.l)
        }
    }
}
