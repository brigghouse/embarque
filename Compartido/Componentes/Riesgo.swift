import CelosiaKit
import SwiftUI

extension BCBPRiesgo {
    var color: Color {
        switch self {
        case .alto: return Tema.Tinte.riesgoAlto
        case .medio: return Tema.Tinte.riesgoMedio
        case .bajo: return Tema.Tinte.riesgoBajo
        case .tecnico: return Tema.Tinte.tinta3
        case .opaco: return Tema.Tinte.tinta
        }
    }

    /// Rombos rellenos de los tres: el nivel se distingue sin color.
    var rombosRellenos: Int {
        switch self {
        case .alto: return 3
        case .medio: return 2
        case .bajo: return 1
        case .tecnico, .opaco: return 0
        }
    }
}

/// Nivel de riesgo: tres rombos y el nombre del nivel. Opaco: una banda maciza.
struct SelloRiesgo: View {
    let riesgo: BCBPRiesgo
    /// Campo vacío: todos los rombos en contorno.
    var vacio = false
    var soloRombos = false

    var body: some View {
        HStack(spacing: 6) {
            if riesgo == .opaco {
                Rectangle().fill(Tema.Tinte.tinta).frame(width: 42, height: 8)
            } else {
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { indice in
                        RomboMarca(relleno: !vacio && indice < riesgo.rombosRellenos, color: riesgo.color)
                    }
                }
            }
            if !soloRombos {
                Rotulo(Formato.nombre(riesgo), color: riesgo == .tecnico ? nil : riesgo.color)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.etiqueta(riesgo))
    }

    static func etiqueta(_ riesgo: BCBPRiesgo) -> String {
        Texto.t("riesgo.a11y", Formato.nombre(riesgo).lowercased())
    }
}

/// Fila de un campo del código: nombre y valor a la izquierda, nivel de riesgo a la derecha.
struct FilaCampo: View {
    let campo: BCBPCampo
    let accion: () -> Void
    @Environment(\.dynamicTypeSize) private var tamano

    private var valor: String? { Formato.valor(campo) }
    private var vacio: Bool { valor == nil }

    var body: some View {
        Button(action: accion) {
            Group {
                if tamano.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        datos
                        SelloRiesgo(riesgo: campo.riesgo, vacio: vacio)
                    }
                } else {
                    HStack(alignment: .center, spacing: Tema.Hueco.s) {
                        datos
                        Spacer(minLength: Tema.Hueco.xs)
                        SelloRiesgo(riesgo: campo.riesgo, vacio: vacio)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Estilo.tinta3)
                    }
                }
            }
            .padding(.horizontal, Tema.Hueco.m)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: Tema.Forma.altoFila, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(EstiloFila())
        .accessibilityLabel(etiqueta)
        .accessibilityIdentifier("campo.\(campo.item)")
    }

    private var datos: some View {
        VStack(alignment: .leading, spacing: 2) {
            Rotulo(Formato.nombre(item: campo.item))
            if let valor {
                Text(valor)
                    .font(Tema.Letra.dato)
                    .foregroundStyle(Tema.Tinte.tinta)
                    .multilineTextAlignment(.leading)
            } else {
                Text(verbatim: "—").font(Tema.Letra.dato).foregroundStyle(Estilo.tinta3)
            }
            if campo.estado == .parcial {
                Text(Texto.t("campo.incompleto")).font(Tema.Letra.nota).foregroundStyle(Tema.Tinte.riesgoMedio)
            }
        }
    }

    private var etiqueta: String {
        var partes = [Formato.nombre(item: campo.item)]
        if campo.estado == .vacio || campo.valorLimpio.isEmpty {
            partes.append(Texto.t("comun.sinDato"))
        } else {
            // Los códigos se deletrean; los textos largos y opacos, no.
            partes.append(campo.valorLimpio.count <= 16 ? Texto.deletreado(campo.valorLimpio) : campo.valorLimpio)
        }
        if campo.estado == .parcial { partes.append(Texto.t("campo.incompleto")) }
        partes.append(SelloRiesgo.etiqueta(campo.riesgo))
        return partes.joined(separator: ", ")
    }
}

/// Cabecera de grupo: «IDENTIDAD · 2».
struct CabeceraGrupo: View {
    private let texto: String

    init(_ texto: String, recuento: Int? = nil) {
        if let recuento {
            self.texto = texto + " · \(recuento)"
        } else {
            self.texto = texto
        }
    }

    var body: some View {
        Rotulo(texto)
            .padding(.top, Tema.Hueco.xl)
            .padding(.bottom, Tema.Hueco.xs)
            .padding(.leading, Tema.Hueco.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Medidor de exposición: cuántos datos de riesgo alto y medio lleva la tarjeta, un rombo por
/// dato. En la exportación, los rombos de lo tapado pasan a cerrados.
struct MedidorExposicion: View {
    let marcas: [MarcaExposicion]
    @ScaledMetric(relativeTo: .largeTitle) private var cifra: CGFloat = 40
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    @State private var cerrados = 0

    private static let maximoDeRombos = 36

    private var altos: Int { marcas.filter(\.alto).count }
    private var medios: Int { marcas.count - altos }

    var body: some View {
        VStack(alignment: .leading, spacing: Tema.Hueco.xs) {
            if altos == 0 {
                HStack(spacing: Tema.Hueco.xs) {
                    RomboMarca(relleno: false, color: Tema.Tinte.persiana)
                    Text(Texto.t("medidor.ninguno")).font(Tema.Letra.subtitulo).foregroundStyle(Tema.Tinte.tinta)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Tema.Hueco.xs) {
                    Text(verbatim: "\(altos)")
                        .font(Tema.Letra.ruta(cifra))
                        .foregroundStyle(Tema.Tinte.tinta)
                    Text(Texto.t(altos == 1 ? "medidor.altos.uno" : "medidor.altos.varios"))
                        .font(Tema.Letra.subtitulo)
                        .foregroundStyle(Tema.Tinte.tinta)
                }
            }
            if medios > 0 {
                Text(Texto.t(altos == 0 ? "medidor.medios.solo" : "medidor.medios", medios))
                    .font(Tema.Letra.nota)
                    .foregroundStyle(Tema.Tinte.tinta2)
            }
            if !marcas.isEmpty {
                HStack(alignment: .center, spacing: Tema.Hueco.xs) {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: Tema.Forma.rombo, maximum: Tema.Forma.rombo), spacing: 4)],
                        alignment: .leading,
                        spacing: 4
                    ) {
                        ForEach(marcas.prefix(Self.maximoDeRombos)) { marca in
                            rombo(marca)
                        }
                    }
                    if marcas.count > Self.maximoDeRombos {
                        Text(verbatim: "+\(marcas.count - Self.maximoDeRombos)")
                            .font(Tema.Letra.bruto)
                            .foregroundStyle(Tema.Tinte.tinta2)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiqueta)
        .accessibilityIdentifier("medidor")
        .task {
            // Los rombos se cierran uno a uno, 60 ms entre ellos.
            guard !sinMovimiento else {
                cerrados = marcas.count
                return
            }
            for indice in 0..<marcas.count {
                try? await Task.sleep(for: .milliseconds(60))
                withAnimation(Tema.Movimiento.rapido) { cerrados = indice + 1 }
            }
        }
    }

    private var etiqueta: String {
        let tapados = marcas.filter(\.tapado).count
        let base = Texto.t("medidor.a11y", altos, medios)
        return tapados == 0 ? base : base + ". " + Texto.t("medidor.tapados.a11y", tapados)
    }

    @ViewBuilder
    private func rombo(_ marca: MarcaExposicion) -> some View {
        if marca.tapado && marca.id < cerrados {
            RomboMarca(relleno: true, color: Tema.Tinte.tinta)
        } else if marca.alto {
            RomboMarca(relleno: true, color: Tema.Tinte.riesgoAlto)
        } else {
            RomboMarca(relleno: false, color: Tema.Tinte.riesgoMedio)
        }
    }
}
