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

    func activar(_ id: UUID, _ activa: Bool) { activar([id], activa) }

    func activar(_ ids: [UUID], _ activa: Bool) {
        let cambian = zonas.indices.filter { ids.contains(zonas[$0].id) && zonas[$0].activa != activa }
        guard !cambian.isEmpty else { return }
        marcarCambio()
        for indice in cambian { zonas[indice].activa = activa }
    }

    /// Un dato, con todos los sitios en que sale (matriz y talón). Cada zona dibujada a mano va aparte.
    struct Grupo: Identifiable {
        let id: UUID
        var zonas: [ZonaTapada]
    }

    var grupos: [Grupo] {
        var grupos: [Grupo] = []
        for zona in zonas {
            if zona.origen != .manual, let indice = grupos.firstIndex(where: { $0.zonas[0].origen == zona.origen }) {
                grupos[indice].zonas.append(zona)
            } else {
                grupos.append(Grupo(id: zona.id, zonas: [zona]))
            }
        }
        return grupos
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
}

/// Tapar datos: la imagen arriba y, debajo, un interruptor por zona.
struct EditorVista: View {
    @Bindable var trabajo: TrabajoTapado
    /// Solo en la extensión: «Hecho» en la pantalla de exportación cierra la hoja.
    var alTerminar: (() -> Void)?

    @Environment(\.dismiss) private var volver
    @State private var comprobando = false
    @State private var fallo = false
    @State private var publicacion: PublicacionLista?
    @State private var foco: UUID?

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                LienzoVista(trabajo: trabajo, foco: $foco)
                    .frame(height: altoDelLienzo(en: proxy.size))
                lista
            }
        }
        .background(Color(.systemGroupedBackground))
        .barraInferior {
            if fallo { Aviso(Texto.t("editor.fallo")) }
            Button(action: comprobar) {
                EtiquetaAncha(
                    titulo: Texto.t(comprobando ? "comun.cargando.comprobando" : "editor.comprobar"), cargando: comprobando
                )
            }
            .botonPrincipal()
            .disabled(comprobando)
            .accessibilityIdentifier(Identificadores.editorComprobar)
        }
        .navigationTitle(Texto.t("editor.titulo"))
        .navigationBarTitleDisplayMode(.inline)
        // Sin el gesto de volver: arrastrar desde el borde crea una zona.
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(Texto.t("comun.cancelar")) { volver() }
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button(Texto.t("comun.deshacer"), systemImage: "arrow.uturn.backward") {
                    withAnimation { trabajo.deshacer() }
                }
                .disabled(!trabajo.puedeDeshacer)
                .accessibilityIdentifier(Identificadores.editorDeshacer)
                Button(Texto.t("editor.nuevaZona"), systemImage: "plus", action: nuevaZona)
                    .accessibilityIdentifier(Identificadores.editorNueva)
            }
        }
        .navigationDestination(item: $publicacion) { lista in
            ExportacionVista(lista: lista, trabajo: trabajo, alTerminar: alTerminar)
        }
    }

    /// La imagen a todo el ancho, sin pasar de algo más de media pantalla.
    private func altoDelLienzo(en espacio: CGSize) -> CGFloat {
        let imagen = trabajo.imagen.tamano
        let natural = (espacio.width - 24) * imagen.height / max(imagen.width, 1) + 24
        return min(max(natural, 190), max(espacio.height * 0.55, 1))
    }

    private func nuevaZona() {
        let ancho: CGFloat = 1.0 / 3, alto: CGFloat = 0.2
        withAnimation {
            foco = trabajo.anadir(CGRect(x: (1 - ancho) / 2, y: (1 - alto) / 2, width: ancho, height: alto))
        }
    }

    private func comprobar() {
        comprobando = true
        fallo = false
        Task {
            do {
                publicacion = PublicacionLista(try await Publicador.publicar(
                    trabajo.imagen, zonas: trabajo.zonas, documento: trabajo.documento,
                    formato: Ajustes.calidad.formato, letraPequena: trabajo.letraPequena
                ))
            } catch {
                fallo = true
            }
            comprobando = false
        }
    }

    // MARK: Zonas

    private var lista: some View {
        ScrollViewReader { desplazador in
            List {
                if !avisos.isEmpty {
                    Section { ForEach(avisos, id: \.self) { Aviso($0) } }
                }
                Section {
                    ForEach(trabajo.grupos) { fila($0) }
                } header: {
                    if !trabajo.zonas.isEmpty { Text(Texto.t("editor.lista.titulo")) }
                } footer: {
                    Text(Texto.t("editor.ayuda"))
                }
            }
            .headerProminence(.increased)
            .onChange(of: trabajo.seleccion) { _, nueva in
                guard let grupo = trabajo.grupos.first(where: { $0.zonas.contains { $0.id == nueva } }) else { return }
                withAnimation { desplazador.scrollTo(grupo.id) }
            }
        }
    }

    private var avisos: [String] {
        var avisos: [String] = []
        if let pagina = trabajo.pagina { avisos.append(Texto.t("editor.pagina", pagina.total, pagina.numero)) }
        if !trabajo.textoDisponible || !trabajo.hayTexto {
            avisos.append(Texto.t("editor.sinTexto"))
        } else if trabajo.documento == nil {
            avisos.append(Texto.t("editor.sinTarjeta"))
        }
        if trabajo.letraPequena {
            avisos.append(Texto.t("editor.letraPequena"))
        } else if trabajo.imagenPequena {
            avisos.append(Texto.t("editor.pequena"))
        }
        return avisos
    }

    private func fila(_ grupo: TrabajoTapado.Grupo) -> some View {
        let zona = grupo.zonas[0]
        let nombre = trabajo.nombre(zona)
        let elegida = grupo.zonas.contains { $0.id == trabajo.seleccion }
        return HStack(spacing: 12) {
            Button {
                // Cada toque pasa al siguiente sitio en que sale el dato.
                let actual = grupo.zonas.firstIndex { $0.id == trabajo.seleccion }
                let siguiente = grupo.zonas[actual.map { ($0 + 1) % grupo.zonas.count } ?? 0].id
                trabajo.seleccion = siguiente
                foco = siguiente
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(nombre)
                    if grupo.zonas.count > 1 {
                        Text(Texto.t("editor.sitios", grupo.zonas.count)).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
                // La fila ya deja aire arriba y abajo: no crece por esto.
                .padding(.vertical, -7)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(elegida ? .isSelected : [])
            if elegida, zona.origen == .manual {
                // El tamaño va dentro del botón: por fuera solo reserva hueco y no responde al dedo.
                Button(role: .destructive) {
                    withAnimation { trabajo.quitar(zona.id) }
                } label: {
                    Label(Texto.t("editor.quitarZona"), systemImage: "trash")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .tint(.red)
                .accessibilityIdentifier(Identificadores.editorQuitar)
            }
            Toggle(nombre, isOn: Binding(
                get: { grupo.zonas.allSatisfy(\.activa) },
                set: { trabajo.activar(grupo.zonas.map(\.id), $0) }
            ))
            .labelsHidden()
            .tint(.tinteBoton)
            .accessibilityIdentifier(Self.identificador(zona))
        }
        .listRowBackground(elegida ? Color.tinte.opacity(0.14) : nil)
        .id(grupo.id)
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
