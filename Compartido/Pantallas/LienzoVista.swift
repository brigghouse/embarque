import CelosiaKit
import SwiftUI
import UIKit

/// Lienzo del editor: la imagen, las zonas y los gestos. Un dedo toca, crea, mueve y redimensiona;
/// dos dedos amplían y desplazan. Todo se puede hacer también desde la bandeja y con acciones de VoiceOver.
struct LienzoVista: View {
    let trabajo: TrabajoTapado
    /// Zona en la que hay que centrar la vista (la elegida en la bandeja).
    @Binding var foco: UUID?
    let alTocar: () -> Void

    @State private var ampliacion: CGFloat = 1
    @State private var desplazamiento: CGSize = .zero
    @State private var gesto: GestoEnCurso?

    private enum GestoEnCurso {
        case crear(desde: CGPoint, id: UUID?)
        case mover(id: UUID, original: CGRect, desde: CGPoint)
        case redimensionar(id: UUID, original: CGRect, esquina: Esquina)
    }

    var body: some View {
        GeometryReader { proxy in
            let geometria = self.geometria(proxy.size)
            let marco = geometria.marco
            ZStack(alignment: .topLeading) {
                Image(decorative: trabajo.imagen.cgImage, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: marco.width, height: marco.height)
                    .position(x: marco.midX, y: marco.midY)
                ForEach(Array(trabajo.zonas.enumerated()), id: \.element.id) { _, zona in
                    let rect = geometria.enPantalla(zona.rect)
                    ZonaEnLienzo(
                        zona: zona, imagen: trabajo.imagen.tamano, escala: marco.width / max(trabajo.imagen.tamano.width, 1),
                        elegida: zona.id == trabajo.seleccion
                    )
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Texto.t(
                        zona.activa ? "editor.zona.a11y.activa" : "editor.zona.a11y.inactiva", trabajo.nombre(zona)
                    ))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { trabajo.activar(zona.id, !zona.activa) }
                    .accessibilityActions { acciones(zona, geometria) }
                }
                CapaGestos(
                    tocar: { tocar($0, geometria) },
                    arrastrar: { fase, inicio, actual in arrastrar(fase, inicio, actual, geometria) },
                    ampliar: { factor, ancla in aplicar(self.geometria(proxy.size).ampliada(por: factor, en: ancla)) },
                    desplazar: { cambio in
                        var nueva = self.geometria(proxy.size)
                        nueva.desplazamiento.width += cambio.x
                        nueva.desplazamiento.height += cambio.y
                        aplicar(nueva.limitada())
                    }
                )
                .accessibilityHidden(true)
            }
            .clipped()
            .onChange(of: foco) { _, nuevo in
                guard let nuevo, let zona = trabajo.zonas.first(where: { $0.id == nuevo }) else { return }
                withAnimation(Tema.Movimiento.muelle) { aplicar(self.geometria(proxy.size).centrada(en: zona.rect)) }
                foco = nil
            }
        }
        .background(Tema.Tinte.papelHundido)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(Identificadores.editorLienzo)
    }

    private func geometria(_ tamano: CGSize) -> GeometriaLienzo {
        GeometriaLienzo(
            lienzo: tamano, imagen: trabajo.imagen.tamano, ampliacion: ampliacion, desplazamiento: desplazamiento
        )
    }

    private func aplicar(_ geometria: GeometriaLienzo) {
        ampliacion = geometria.ampliacion
        desplazamiento = geometria.desplazamiento
    }

    // MARK: Gestos

    /// La zona más pequeña bajo el dedo, con un margen para las zonas finas.
    private func zona(en punto: CGPoint, _ geometria: GeometriaLienzo) -> ZonaTapada? {
        trabajo.zonas
            .filter { zona in
                let rect = geometria.enPantalla(zona.rect)
                let dx = max(0, (Tema.Forma.toque - rect.width) / 2), dy = max(0, (Tema.Forma.toque - rect.height) / 2)
                return rect.insetBy(dx: -dx, dy: -dy).contains(punto)
            }
            .min { distancia($0, punto, geometria) < distancia($1, punto, geometria) }
    }

    private func distancia(_ zona: ZonaTapada, _ punto: CGPoint, _ geometria: GeometriaLienzo) -> CGFloat {
        let rect = geometria.enPantalla(zona.rect)
        let dx = max(rect.minX - punto.x, 0, punto.x - rect.maxX), dy = max(rect.minY - punto.y, 0, punto.y - rect.maxY)
        // Primero la que contiene el punto; entre varias, la más pequeña.
        return hypot(dx, dy) * 10_000 + rect.width * rect.height / 10_000
    }

    private func tocar(_ punto: CGPoint, _ geometria: GeometriaLienzo) {
        alTocar()
        guard let zona = zona(en: punto, geometria) else {
            trabajo.seleccion = nil
            return
        }
        if trabajo.seleccion == zona.id {
            withAnimation(Tema.Movimiento.rapido) { trabajo.activar(zona.id, !zona.activa) }
        } else {
            withAnimation(Tema.Movimiento.muelle) { trabajo.seleccion = zona.id }
        }
    }

    private func arrastrar(_ fase: CapaGestos.Fase, _ inicio: CGPoint, _ actual: CGPoint, _ geometria: GeometriaLienzo) {
        switch fase {
        case .empieza:
            alTocar()
            gesto = empezar(en: inicio, geometria)
        case .cambia:
            mover(desde: inicio, hasta: actual, geometria)
        case .acaba:
            gesto = nil
        case .cancelada:
            // Otro dedo ha convertido el gesto en ampliación: se deshace lo que llevaba.
            switch gesto {
            case .crear(_, .some), .mover, .redimensionar: trabajo.deshacer()
            default: break
            }
            gesto = nil
        }
    }

    private func empezar(en punto: CGPoint, _ geometria: GeometriaLienzo) -> GestoEnCurso {
        if let elegida = trabajo.elegida {
            let rect = geometria.enPantalla(elegida.rect)
            let asa = Esquina.allCases
                .map { ($0, hypot($0.punto(en: rect).x - punto.x, $0.punto(en: rect).y - punto.y)) }
                .min { $0.1 < $1.1 }
            // En una zona pequeña el centro sigue sirviendo para mover: el asa no llega más allá de un tercio.
            let dentro = rect.contains(punto)
            let alcance = dentro ? min(Tema.Forma.toque / 2, min(rect.width, rect.height) / 3) : Tema.Forma.toque / 2
            if let asa, asa.1 <= alcance {
                trabajo.marcarCambio()
                return .redimensionar(id: elegida.id, original: elegida.rect, esquina: asa.0)
            }
            if dentro {
                trabajo.marcarCambio()
                return .mover(id: elegida.id, original: elegida.rect, desde: punto)
            }
        }
        return .crear(desde: punto, id: nil)
    }

    private func mover(desde inicio: CGPoint, hasta actual: CGPoint, _ geometria: GeometriaLienzo) {
        let marco = geometria.marco
        switch gesto {
        case .crear(let desde, let id):
            let rect = FormaZona.entre(
                geometria.enImagen(desde), geometria.enImagen(actual), minimo: geometria.minimo
            )
            if let id {
                trabajo.colocar(id, en: rect)
            } else {
                gesto = .crear(desde: desde, id: trabajo.anadir(rect))
            }
        case .mover(let id, let original, let desde):
            trabajo.colocar(id, en: FormaZona.movida(
                original, dx: (actual.x - desde.x) / marco.width, dy: (actual.y - desde.y) / marco.height
            ))
        case .redimensionar(let id, let original, let esquina):
            trabajo.colocar(id, en: FormaZona.redimensionada(
                original, esquina: esquina, hasta: geometria.enImagen(actual), minimo: geometria.minimo
            ))
        case nil:
            break
        }
    }

    // MARK: VoiceOver

    @ViewBuilder
    private func acciones(_ zona: ZonaTapada, _ geometria: GeometriaLienzo) -> some View {
        let dx = 10 / geometria.marco.width, dy = 10 / geometria.marco.height
        Button(Texto.t("editor.a11y.arriba")) { cambiar(zona, FormaZona.movida(zona.rect, dx: 0, dy: -dy)) }
        Button(Texto.t("editor.a11y.abajo")) { cambiar(zona, FormaZona.movida(zona.rect, dx: 0, dy: dy)) }
        Button(Texto.t("editor.a11y.izquierda")) { cambiar(zona, FormaZona.movida(zona.rect, dx: -dx, dy: 0)) }
        Button(Texto.t("editor.a11y.derecha")) { cambiar(zona, FormaZona.movida(zona.rect, dx: dx, dy: 0)) }
        Button(Texto.t("editor.a11y.agrandar")) {
            cambiar(zona, FormaZona.escalada(zona.rect, por: 1.15, minimo: geometria.minimo))
        }
        Button(Texto.t("editor.a11y.reducir")) {
            cambiar(zona, FormaZona.escalada(zona.rect, por: 1 / 1.15, minimo: geometria.minimo))
        }
        if zona.origen == .manual {
            Button(Texto.t("editor.quitarZona")) { trabajo.quitar(zona.id) }
        }
    }

    private func cambiar(_ zona: ZonaTapada, _ rect: CGRect) {
        trabajo.marcarCambio()
        trabajo.colocar(zona.id, en: rect)
    }
}

/// Una zona sobre la imagen: tapada (igual que saldrá), rechazada o seleccionada con sus asas.
private struct ZonaEnLienzo: View {
    let zona: ZonaTapada
    let imagen: CGSize
    /// Puntos de pantalla por píxel de imagen.
    let escala: CGFloat
    let elegida: Bool
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        ZStack {
            Rectangle().fill(Tema.Tinte.tapado).opacity(zona.activa ? 1 : 0)
            TramaZona(origen: rectEnPixeles.origin, imagen: imagen, escala: escala)
                .trim(from: 0, to: zona.activa ? 1 : 0)
                .stroke(Tema.Tinte.tapadoTrama, lineWidth: Trama.grosor(paso: paso) * escala)
                .clipped()
                .animation(sinMovimiento ? nil : Tema.Movimiento.cierre, value: zona.activa)
            if elegida {
                contorno(StrokeStyle(lineWidth: 2))
                GeometryReader { proxy in
                    let rect = CGRect(origin: .zero, size: proxy.size)
                    ForEach(Esquina.allCases, id: \.self) { esquina in
                        Circle()
                            .fill(Tema.Tinte.luz)
                            .overlay { Circle().stroke(Estilo.negro, lineWidth: 1.5) }
                            .frame(width: 14, height: 14)
                            .position(esquina.punto(en: rect))
                    }
                }
            } else if !zona.activa {
                contorno(StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
        }
    }

    private var rectEnPixeles: CGRect { zona.rectEnPixeles(ancho: Int(imagen.width), alto: Int(imagen.height)) }
    private var paso: CGFloat { Trama.paso(ladoMenorImagen: min(imagen.width, imagen.height)) }

    private func contorno(_ estilo: StrokeStyle) -> some View {
        ZStack {
            Rectangle().stroke(Estilo.negro, style: StrokeStyle(lineWidth: estilo.lineWidth + 2, dash: estilo.dash))
            Rectangle().stroke(Tema.Tinte.luz, style: estilo)
        }
    }
}

/// La misma trama que pinta `Renderizador`: mismos segmentos, anclados al origen de la imagen.
private struct TramaZona: Shape {
    let origen: CGPoint
    let imagen: CGSize
    let escala: CGFloat

    func path(in rect: CGRect) -> Path {
        var trazo = Path()
        guard escala > 0 else { return trazo }
        let paso = Trama.paso(ladoMenorImagen: min(imagen.width, imagen.height))
        let zona = CGRect(x: origen.x, y: origen.y, width: rect.width / escala, height: rect.height / escala)
        guard Tema.Tapado.tramaEnExportacion, Trama.cabe(en: zona, paso: paso) else { return trazo }
        func punto(_ p: CGPoint) -> CGPoint {
            CGPoint(x: rect.minX + (p.x - origen.x) * escala, y: rect.minY + (p.y - origen.y) * escala)
        }
        for segmento in Trama.segmentos(en: zona, paso: paso) {
            trazo.move(to: punto(segmento.desde))
            trazo.addLine(to: punto(segmento.hasta))
        }
        return trazo
    }
}

/// Capa transparente con los reconocedores de UIKit: SwiftUI no distingue uno de dos dedos al arrastrar.
struct CapaGestos: UIViewRepresentable {
    enum Fase { case empieza, cambia, acaba, cancelada }

    let tocar: (CGPoint) -> Void
    /// Fase, punto inicial y punto actual.
    let arrastrar: (Fase, CGPoint, CGPoint) -> Void
    let ampliar: (CGFloat, CGPoint) -> Void
    let desplazar: (CGPoint) -> Void

    func makeCoordinator() -> Coordinador { Coordinador(self) }

    func makeUIView(context: Context) -> UIView {
        let vista = UIView()
        vista.backgroundColor = .clear
        vista.isMultipleTouchEnabled = true
        let coordinador = context.coordinator
        let toque = UITapGestureRecognizer(target: coordinador, action: #selector(Coordinador.toque(_:)))
        let uno = UIPanGestureRecognizer(target: coordinador, action: #selector(Coordinador.unDedo(_:)))
        uno.maximumNumberOfTouches = 1
        let dos = UIPanGestureRecognizer(target: coordinador, action: #selector(Coordinador.dosDedos(_:)))
        dos.minimumNumberOfTouches = 2
        let pellizco = UIPinchGestureRecognizer(target: coordinador, action: #selector(Coordinador.pellizco(_:)))
        for reconocedor in [toque, uno, dos, pellizco] {
            reconocedor.delegate = coordinador
            vista.addGestureRecognizer(reconocedor)
        }
        coordinador.dos = dos
        coordinador.pellizcoReconocedor = pellizco
        return vista
    }

    func updateUIView(_ vista: UIView, context: Context) { context.coordinator.capa = self }

    @MainActor
    final class Coordinador: NSObject, UIGestureRecognizerDelegate {
        var capa: CapaGestos
        weak var dos: UIPanGestureRecognizer?
        weak var pellizcoReconocedor: UIPinchGestureRecognizer?
        private var inicio: CGPoint = .zero

        init(_ capa: CapaGestos) { self.capa = capa }

        @objc func toque(_ gesto: UITapGestureRecognizer) { capa.tocar(gesto.location(in: gesto.view)) }

        @objc func unDedo(_ gesto: UIPanGestureRecognizer) {
            let actual = gesto.location(in: gesto.view)
            switch gesto.state {
            case .began:
                // El reconocedor arranca tras unos puntos: el inicio real es donde se apoyó el dedo.
                let recorrido = gesto.translation(in: gesto.view)
                inicio = CGPoint(x: actual.x - recorrido.x, y: actual.y - recorrido.y)
                capa.arrastrar(.empieza, inicio, actual)
            case .changed:
                capa.arrastrar(.cambia, inicio, actual)
            case .ended:
                capa.arrastrar(.acaba, inicio, actual)
            case .cancelled, .failed:
                capa.arrastrar(.cancelada, inicio, actual)
            default:
                break
            }
        }

        @objc func dosDedos(_ gesto: UIPanGestureRecognizer) {
            guard gesto.state == .changed else { return }
            capa.desplazar(gesto.translation(in: gesto.view))
            gesto.setTranslation(.zero, in: gesto.view)
        }

        @objc func pellizco(_ gesto: UIPinchGestureRecognizer) {
            guard gesto.state == .changed else { return }
            capa.ampliar(gesto.scale, gesto.location(in: gesto.view))
            gesto.scale = 1
        }

        func gestureRecognizer(
            _ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer
        ) -> Bool {
            let par: [UIGestureRecognizer?] = [dos, pellizcoReconocedor]
            return par.contains { $0 === a } && par.contains { $0 === b }
        }
    }
}
