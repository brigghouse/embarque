import SwiftUI

/// Bloque de celosía tono sobre tono con algunos rombos marcados. Decorativo.
///
/// Los rombos se colocan en celdas de la trama: con paso `p` y alto `h`, los centros caen en
/// `x = minX − h/2 + m·p/2`, `y = h/2 + n·p/2`, con `m + n` impar.
struct BloqueCelosia: View {
    struct Celda: Hashable {
        let m: Int
        let n: Int
    }

    var encendidas: [Celda] = []
    var color: Color = Tema.Tinte.luz
    @Environment(\.colorSchemeContrast) private var contraste

    var body: some View {
        GeometryReader { proxy in
            let paso = Tema.Forma.pasoTrama
            let alto = proxy.size.height
            ZStack(alignment: .topLeading) {
                if contraste != .increased {
                    TramaCelosia().stroke(Tema.Tinte.trama, lineWidth: Tema.Forma.listonTrama)
                }
                ForEach(encendidas, id: \.self) { celda in
                    Rombo()
                        .fill(color)
                        .frame(width: paso - 3, height: paso - 3)
                        .position(
                            x: -alto / 2 + CGFloat(celda.m) * paso / 2,
                            y: alto / 2 + CGFloat(celda.n) * paso / 2
                        )
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    /// Celda más cercana al centro de un bloque de ese tamaño.
    static func central(ancho: CGFloat, alto: CGFloat) -> Celda {
        let paso = Tema.Forma.pasoTrama
        let m = Int(((ancho / 2 + alto / 2) / (paso / 2)).rounded())
        return Celda(m: m.isMultiple(of: 2) ? m + 1 : m, n: 0)
    }
}

/// Indicador de carga: tres rombos que se llenan de izquierda a derecha.
struct Cargando: View {
    let texto: String
    var enLinea = false
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    @State private var fase = 0

    var body: some View {
        Group {
            if enLinea {
                HStack(spacing: Tema.Hueco.s) {
                    indicador
                    Text(texto)
                }
            } else {
                VStack(spacing: Tema.Hueco.s) {
                    indicador
                    Text(texto).font(Tema.Letra.nota).foregroundStyle(Tema.Tinte.tinta2)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texto)
        .task {
            guard !sinMovimiento else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(225))
                withAnimation(Tema.Movimiento.rapido) { fase = (fase + 1) % 4 }
            }
        }
    }

    @ViewBuilder private var indicador: some View {
        if sinMovimiento {
            ProgressView()
        } else {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { indice in
                    if indice < fase {
                        RomboMarca(relleno: true, color: Tema.Tinte.persiana)
                    } else {
                        RomboMarca(relleno: false, color: Tema.Tinte.tinta3)
                    }
                }
            }
        }
    }
}

/// Estado vacío o de error: bloque de celosía con un rombo encendido, título y cuerpo.
struct EstadoVacio<Acciones: View>: View {
    private let titulo: String
    private let cuerpo: String
    private let acciones: Acciones

    init(titulo: String, cuerpo: String, @ViewBuilder acciones: () -> Acciones) {
        self.titulo = titulo
        self.cuerpo = cuerpo
        self.acciones = acciones()
    }

    var body: some View {
        VStack(spacing: 0) {
            BloqueCelosia(encendidas: [BloqueCelosia.central(ancho: 120, alto: 120)])
                .frame(width: 120, height: 120)
            Text(titulo)
                .font(Tema.Letra.titulo)
                .foregroundStyle(Tema.Tinte.tinta)
                .multilineTextAlignment(.center)
                .padding(.top, Tema.Hueco.xl)
                .accessibilityAddTraits(.isHeader)
            Text(cuerpo)
                .font(Tema.Letra.cuerpo)
                .foregroundStyle(Tema.Tinte.tinta2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)
                .padding(.top, Tema.Hueco.xs)
            acciones
                .padding(.top, Tema.Hueco.xl)
        }
        .padding(Tema.Hueco.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension EstadoVacio where Acciones == EmptyView {
    init(titulo: String, cuerpo: String) {
        self.init(titulo: titulo, cuerpo: cuerpo) { EmptyView() }
    }
}
