import CelosiaKit
import SwiftUI

/// Una imagen que se va a tapar, con la propuesta de zonas del núcleo.
@MainActor
@Observable
final class TrabajoTapado: Identifiable, Hashable {
    nonisolated let id = UUID()
    let imagen: ImagenTarjeta
    /// `nil` si se tapa a mano una imagen en la que no se leyó ninguna tarjeta.
    let documento: BCBPDocumento?
    let textoDisponible: Bool
    let hayTexto: Bool
    /// El texto es demasiado pequeño para fiarse de la comprobación.
    var letraPequena = false
    /// Página que se prepara, si venía de un PDF de varias.
    var pagina: (numero: Int, total: Int)?

    private(set) var zonas: [ZonaTapada]
    private var anteriores: [[ZonaTapada]] = []
    var seleccion: UUID?

    init(_ analisis: AnalisisTarjeta) {
        imagen = analisis.imagen
        documento = analisis.documento
        textoDisponible = analisis.textoDisponible
        hayTexto = !analisis.textos.isEmpty
        zonas = analisis.zonas
        pagina = analisis.pagina
        letraPequena = analisis.letraPequena
    }

    init(imagen: ImagenTarjeta, documento: BCBPDocumento?, zonas: [ZonaTapada]) {
        self.imagen = imagen
        self.documento = documento
        self.zonas = zonas
        textoDisponible = true
        hayTexto = true
    }

    nonisolated static func == (a: TrabajoTapado, b: TrabajoTapado) -> Bool { a.id == b.id }
    nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }

    var puedeDeshacer: Bool { !anteriores.isEmpty }
    var elegida: ZonaTapada? { zonas.first { $0.id == seleccion } }
    /// Lado menor por debajo de 600 px: la detección puede fallar.
    var imagenPequena: Bool { min(imagen.ancho, imagen.alto) < 600 }

    /// Guarda el estado actual para poder volver a él. Un gesto entero cuenta como un cambio.
    func marcarCambio() {
        anteriores.append(zonas)
        if anteriores.count > 50 { anteriores.removeFirst() }
    }

    func deshacer() {
        guard let previas = anteriores.popLast() else { return }
        zonas = previas
        if !zonas.contains(where: { $0.id == seleccion }) { seleccion = nil }
    }

    func activar(_ id: UUID, _ activa: Bool) {
        guard let indice = zonas.firstIndex(where: { $0.id == id }), zonas[indice].activa != activa else { return }
        marcarCambio()
        zonas[indice].activa = activa
    }

    /// Cambia la forma sin apuntar otro paso de deshacer: el gesto llama antes a `marcarCambio`.
    func colocar(_ id: UUID, en rect: CGRect) {
        guard let indice = zonas.firstIndex(where: { $0.id == id }) else { return }
        zonas[indice].rect = rect
    }

    @discardableResult
    func anadir(_ rect: CGRect) -> UUID {
        marcarCambio()
        let zona = ZonaTapada(rect: rect, origen: .manual)
        zonas.append(zona)
        seleccion = zona.id
        return zona.id
    }

    func quitar(_ id: UUID) {
        guard zonas.contains(where: { $0.id == id }) else { return }
        marcarCambio()
        zonas.removeAll { $0.id == id }
        if seleccion == id { seleccion = nil }
    }

    /// Tapa lo que el verificador todavía lee en la imagen final: reactiva la zona que ya hubiera en
    /// ese sitio o añade una nueva, y la deja seleccionada.
    func taparPendientes(_ pendientes: [ZonaTapada]) {
        guard !pendientes.isEmpty else { return }
        marcarCambio()
        var primera: UUID?
        for pendiente in pendientes {
            let centro = CGPoint(x: pendiente.rect.midX, y: pendiente.rect.midY)
            if let indice = zonas.firstIndex(where: {
                !$0.activa && $0.origen == pendiente.origen && $0.rect.contains(centro)
            }) {
                zonas[indice].activa = true
                zonas[indice].rect = zonas[indice].rect.union(pendiente.rect)
                primera = primera ?? zonas[indice].id
            } else {
                zonas.append(pendiente)
                primera = primera ?? pendiente.id
            }
        }
        seleccion = primera
    }

    func nombre(_ zona: ZonaTapada) -> String {
        switch zona.origen {
        case .codigo:
            return Texto.t("editor.zona.codigo")
        case .texto(let item):
            return Formato.nombre(item: item)
        case .manual:
            let manuales = zonas.filter { $0.origen == .manual }
            return Texto.t("editor.zona.manual", (manuales.firstIndex { $0.id == zona.id } ?? 0) + 1)
        }
    }

    func riesgo(_ zona: ZonaTapada) -> BCBPRiesgo? {
        switch zona.origen {
        case .codigo: .alto
        case .texto(let item): CatalogoCampos.ficha(item: item)?.riesgo
        case .manual: nil
        }
    }
}

/// P6 · Editor de la versión publicable: lienzo, bandeja «qué se tapa» y botón de comprobar.
struct EditorVista: View {
    @Bindable var trabajo: TrabajoTapado
    /// Solo en la extensión: «Hecho» en la pantalla de exportación cierra la hoja.
    var alTerminar: (() -> Void)?

    @Environment(\.dismiss) private var volver
    @State private var ayudaVisible = true
    @State private var comprobando = false
    @State private var fallo = false
    @State private var publicacion: PublicacionLista?
    @State private var foco: UUID?
    @State private var altoBandeja: CGFloat = 220
    @Environment(\.dynamicTypeSize) private var tamano
    @State private var altoAlEmpezar: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                LienzoVista(trabajo: trabajo, foco: $foco) {
                    withAnimation(Tema.Movimiento.rapido) { ayudaVisible = false }
                }
                .overlay(alignment: .top) {
                    if ayudaVisible, !tamano.isAccessibilitySize {
                        Aviso(tipo: .informacion, texto: Texto.t("editor.ayuda"))
                            .padding(Tema.Hueco.s)
                            .allowsHitTesting(false)
                    }
                }
                bandeja(maximo: proxy.size.height * 0.6)
            }
        }
        .background(Tema.Tinte.papelHundido)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ZonaInferior {
                if fallo {
                    Aviso(tipo: .error, texto: Texto.t("editor.fallo"))
                }
                BotonPrincipal(
                    titulo: Texto.t(comprobando ? "comun.cargando.comprobando" : "editor.comprobar"),
                    cargando: comprobando
                ) { comprobar() }
                .accessibilityIdentifier(Identificadores.editorComprobar)
            }
        }
        .navigationTitle(Texto.t("editor.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(Texto.t("comun.cancelar")) {
                    volver()
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    withAnimation(Tema.Movimiento.rapido) { trabajo.deshacer() }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(!trabajo.puedeDeshacer)
                .accessibilityLabel(Texto.t("comun.deshacer"))
                .accessibilityIdentifier(Identificadores.editorDeshacer)
            }
        }
        .pantallaCelosia()
        .navigationDestination(item: $publicacion) { lista in
            ExportacionVista(lista: lista, trabajo: trabajo, alTerminar: alTerminar)
        }
        .sensoryFeedback(.selection, trigger: trabajo.zonas.filter(\.activa).count)
    }

    private func comprobar() {
        comprobando = true
        fallo = false
        Task {
            do {
                let resultado = try await Publicador.publicar(
                    trabajo.imagen, zonas: trabajo.zonas, documento: trabajo.documento, formato: Ajustes.calidad.formato, trama: Tema.Tapado.tramaEnExportacion,
                    letraPequena: trabajo.letraPequena
                )
                publicacion = PublicacionLista(resultado)
            } catch {
                fallo = true
            }
            comprobando = false
        }
    }

    // MARK: Bandeja «Qué se tapa»

    private func bandeja(maximo: CGFloat) -> some View {
        let alto = min(max(tamano.isAccessibilitySize ? altoBandeja + 60 : altoBandeja, 150), max(maximo, 150))
        return VStack(spacing: 0) {
            Capsule()
                .fill(Estilo.borde)
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity, minHeight: 20)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(coordinateSpace: .global)
                        .onChanged { gesto in
                            let inicio = altoAlEmpezar ?? alto
                            altoAlEmpezar = inicio
                            altoBandeja = min(max(inicio - gesto.translation.height, 150), maximo)
                        }
                        .onEnded { _ in altoAlEmpezar = nil }
                )
                .accessibilityHidden(true)
            HStack(spacing: Tema.Hueco.s) {
                Rotulo(Texto.t("editor.lista.titulo") + " · \(trabajo.zonas.filter(\.activa).count)")
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button {
                    ayudaVisible = false
                    let ancho: CGFloat = 1.0 / 3, alto: CGFloat = 0.2
                    withAnimation(Tema.Movimiento.rapido) {
                        foco = trabajo.anadir(CGRect(x: (1 - ancho) / 2, y: (1 - alto) / 2, width: ancho, height: alto))
                    }
                } label: {
                    Label(Texto.t("editor.nuevaZona"), systemImage: "plus.rectangle")
                }
                .buttonStyle(EstiloBotonTexto())
                .accessibilityIdentifier(Identificadores.editorNueva)
            }
            .padding(.horizontal, Tema.Hueco.m)
            ScrollViewReader { desplazador in
                ScrollView {
                    VStack(spacing: 0) {
                        avisos
                        ForEach(trabajo.zonas) { zona in
                            fila(zona).id(zona.id)
                            Filete()
                        }
                    }
                    .padding(.bottom, Tema.Hueco.s)
                }
                .onChange(of: trabajo.seleccion) { _, nueva in
                    if let nueva { withAnimation(Tema.Movimiento.normal) { desplazador.scrollTo(nueva) } }
                }
            }
        }
        .frame(height: alto)
        .background(
            Tema.Tinte.papel,
            in: UnevenRoundedRectangle(topLeadingRadius: Tema.Forma.radioResguardo, topTrailingRadius: Tema.Forma.radioResguardo)
        )
    }

    @ViewBuilder private var avisos: some View {
        VStack(spacing: Tema.Hueco.xs) {
            // Encima de la imagen la taparía casi entera con la letra grande.
            if ayudaVisible, tamano.isAccessibilitySize {
                Aviso(tipo: .informacion, texto: Texto.t("editor.ayuda"))
            }
            if let pagina = trabajo.pagina {
                Aviso(tipo: .aviso, texto: Texto.t("editor.pagina", pagina.total, pagina.numero))
            }
            if !trabajo.textoDisponible || !trabajo.hayTexto {
                Aviso(tipo: .aviso, texto: Texto.t("editor.sinTexto"))
            } else if trabajo.documento == nil {
                Aviso(tipo: .aviso, texto: Texto.t("editor.sinTarjeta"))
            }
            if trabajo.letraPequena {
                Aviso(tipo: .aviso, texto: Texto.t("editor.letraPequena"))
            } else if trabajo.imagenPequena {
                Aviso(tipo: .aviso, texto: Texto.t("editor.pequena"))
            }
        }
        .padding(.horizontal, Tema.Hueco.m)
        .padding(.bottom, Tema.Hueco.xs)
    }

    private func fila(_ zona: ZonaTapada) -> some View {
        let nombre = trabajo.nombre(zona)
        let elegida = zona.id == trabajo.seleccion
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Tema.Hueco.s) {
                Button {
                    ayudaVisible = false
                    trabajo.seleccion = zona.id
                    foco = zona.id
                } label: {
                    HStack(spacing: Tema.Hueco.s) {
                        Text(nombre)
                            .font(Tema.Letra.subtitulo)
                            .foregroundStyle(Tema.Tinte.tinta)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        if let riesgo = trabajo.riesgo(zona) {
                            SelloRiesgo(riesgo: riesgo, soloRombos: true)
                        }
                    }
                    .padding(.vertical, Tema.Hueco.xs)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(elegida ? .isSelected : [])
                Toggle(nombre, isOn: Binding(
                    get: { zona.activa },
                    set: { activa in withAnimation(Tema.Movimiento.rapido) { trabajo.activar(zona.id, activa) } }
                ))
                .labelsHidden()
                .tint(Tema.Tinte.persiana)
                .accessibilityIdentifier(Self.identificador(zona))
            }
            if elegida && zona.origen == .manual {
                BotonTexto(titulo: Texto.t("editor.quitarZona"), destructivo: true) {
                    withAnimation(Tema.Movimiento.rapido) { trabajo.quitar(zona.id) }
                }
                .accessibilityIdentifier(Identificadores.editorQuitar)
            }
        }
        .padding(.horizontal, Tema.Hueco.m)
        .background(elegida ? Tema.Tinte.persianaSuave : Color.clear)
    }

    /// «zona.codigo», «zona.texto.7», «zona.manual».
    static func identificador(_ zona: ZonaTapada) -> String {
        switch zona.origen {
        case .codigo: "zona.codigo"
        case .texto(let item): "zona.texto.\(item)"
        case .manual: "zona.manual"
        }
    }
}
