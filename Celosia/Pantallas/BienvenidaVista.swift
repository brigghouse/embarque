import SwiftUI

/// P1 · Bienvenida: tres páginas, una sola vez.
struct BienvenidaVista: View {
    let terminar: () -> Void
    @State private var pagina = 0

    private static let ultima = 2
    /// Los cinco datos a la vista de la página 1, que en la 2 quedan cerrados.
    private static let celdas: [BloqueCelosia.Celda] = [
        .init(m: 20, n: -7), .init(m: 27, n: 2), .init(m: 38, n: -3), .init(m: 48, n: 5), .init(m: 56, n: -5)
    ]

    var body: some View {
        TabView(selection: $pagina) {
            ForEach(0...Self.ultima, id: \.self) { indice in
                contenido(indice).tag(indice)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(Tema.Tinte.mostrador.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Spacer()
                BotonTexto(titulo: Texto.t("bienvenida.saltar"), accion: terminar)
                    .opacity(pagina < Self.ultima ? 1 : 0)
                    .disabled(pagina == Self.ultima)
                    .accessibilityHidden(pagina == Self.ultima)
                    .accessibilityIdentifier(Identificadores.bienvenidaSaltar)
            }
            .padding(.horizontal, Tema.Hueco.l)
            .background(Tema.Tinte.mostrador)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ZonaInferior {
                HStack(spacing: Tema.Hueco.xs) {
                    ForEach(0...Self.ultima, id: \.self) { indice in
                        RomboMarca(relleno: indice == pagina, color: indice == pagina ? Tema.Tinte.tinta : Tema.Tinte.borde)
                    }
                }
                .padding(.bottom, Tema.Hueco.xxs)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Texto.t("bienvenida.pagina", pagina + 1, Self.ultima + 1))
                BotonPrincipal(titulo: Texto.t(pagina == Self.ultima ? "bienvenida.empezar" : "comun.continuar")) {
                    if pagina == Self.ultima {
                        terminar()
                    } else {
                        withAnimation(Tema.Movimiento.normal) { pagina += 1 }
                    }
                }
                .accessibilityIdentifier(Identificadores.bienvenidaSeguir)
            }
        }
    }

    private func contenido(_ indice: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BloqueCelosia(
                    encendidas: indice == 2 ? [] : Self.celdas,
                    color: indice == 0 ? Tema.Tinte.luz : Tema.Tinte.tinta
                )
                .frame(height: 220)
                .overlay {
                    if indice == 2 { resguardoPequeno }
                }
                VStack(alignment: .leading, spacing: Tema.Hueco.s) {
                    Text(Texto.t("bienvenida.\(indice + 1).titulo"))
                        .font(Tema.Letra.titular)
                        .foregroundStyle(Tema.Tinte.tinta)
                        .accessibilityAddTraits(.isHeader)
                    Text(Texto.t("bienvenida.\(indice + 1).cuerpo"))
                        .font(Tema.Letra.cuerpo)
                        .foregroundStyle(Tema.Tinte.tinta2)
                }
                .padding(.horizontal, Tema.Hueco.l)
                .padding(.vertical, Tema.Hueco.xxl)
                .anchoDeContenido()
            }
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var resguardoPequeno: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 48)
            Perforado()
            Spacer(minLength: 0)
        }
        .frame(width: 120, height: 76)
        .background(Tema.Tinte.papel)
        .clipShape(SiluetaResguardo(corte: 48 + Perforado.alto / 2))
        .accessibilityHidden(true)
    }
}
