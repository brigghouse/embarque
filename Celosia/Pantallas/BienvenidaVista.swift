import SwiftUI

/// Bienvenida: una sola pantalla, con una muestra que se tapa sola.
struct BienvenidaVista: View {
    /// Crece con la letra: con un ancho fijo, el icono acababa pegado al texto.
    @ScaledMetric(relativeTo: .title2) private var anchoIcono: CGFloat = 36
    let terminar: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                MuestraTapandose()
                Text(Texto.t("bienvenida.titulo"))
                    .font(.largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 24) {
                    punto("barcode.viewfinder", "bienvenida.leer")
                    punto("eye.slash", "bienvenida.tapar")
                    punto("iphone", "bienvenida.local")
                }
            }
            .padding(24)
            .padding(.top, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .barraInferior {
            Button(action: terminar) { EtiquetaAncha(titulo: Texto.t("comun.continuar")) }
                .botonPrincipal()
                .accessibilityIdentifier(Identificadores.bienvenidaSeguir)
        }
    }

    private func punto(_ icono: String, _ clave: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icono)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: anchoIcono)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(Texto.t(clave)).font(.headline)
                Text(Texto.t(clave + ".cuerpo")).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Las franjas negras aparecen una a una sobre los datos de la muestra.
private struct MuestraTapandose: View {
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    @State private var imagen: CGImage?
    @State private var cajas: [CGRect] = []
    @State private var tapadas = 0

    var body: some View {
        let forma = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Color(.secondarySystemBackground)
            .aspectRatio(2400.0 / 990, contentMode: .fit)
            .overlay {
                if let imagen { Image(decorative: imagen, scale: 1).resizable().interpolation(.high) }
            }
            .overlay {
                GeometryReader { proxy in
                    ForEach(Array(cajas.enumerated()), id: \.offset) { indice, caja in
                        Rectangle()
                            .fill(.black)
                            .scaleEffect(x: indice < tapadas ? 1 : 0, anchor: .leading)
                            .frame(width: caja.width * proxy.size.width + 6, height: caja.height * proxy.size.height + 4)
                            .position(x: caja.midX * proxy.size.width, y: caja.midY * proxy.size.height)
                    }
                }
            }
            .clipShape(forma)
            .overlay { forma.strokeBorder(Color(.separator), lineWidth: 0.5) }
            .accessibilityElement()
            .accessibilityLabel(Texto.t("bienvenida.muestra.a11y"))
            .accessibilityAddTraits(.isImage)
            .task {
                imagen = Muestra.todas[0].miniatura(lado: 1200)
                cajas = Muestra.todas[0].cajas()
                guard !sinMovimiento else {
                    tapadas = cajas.count
                    return
                }
                try? await Task.sleep(for: .milliseconds(700))
                while tapadas < cajas.count, !Task.isCancelled {
                    withAnimation(.easeOut(duration: 0.25)) { tapadas += 1 }
                    try? await Task.sleep(for: .milliseconds(110))
                }
            }
    }
}
