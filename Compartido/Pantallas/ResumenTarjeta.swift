import CelosiaKit
import SwiftUI

/// Qué revela una tarjeta: su foto con los datos marcados, los tramos y lo más grave primero.
/// Son secciones de `List`; las usan la app y la extensión.
struct ResumenTarjeta: View {
    let documento: BCBPDocumento
    let analisis: AnalisisTarjeta?

    var body: some View {
        let altos = Exposicion.altos(documento), otros = Exposicion.otros(documento)
        if let analisis {
            Section {
                FotoMarcada(analisis: analisis)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
        Section {
            ForEach(documento.tramos, id: \.indice) { TramoVista(tramo: $0) }
            if let aviso = Self.aviso(documento) { Aviso(aviso) }
        }
        if !altos.isEmpty {
            Section {
                ForEach(altos) { campo in
                    NavigationLink {
                        DetalleCampoVista(campo: campo, documento: documento, analisis: analisis)
                    } label: {
                        FilaCampo(campo: campo)
                    }
                }
            } header: {
                Text(altos.count == 1 ? Texto.t("resultado.altos.uno") : Texto.t("resultado.altos", altos.count))
                    .accessibilityIdentifier("resultado.altos")
            } footer: {
                Text(CatalogoCampos.mensaje(.alto).texto())
            }
            .headerProminence(.increased)
        }
        if !otros.isEmpty {
            Section {
                ForEach(otros) { dato in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dato.titulo.texto())
                        Text(dato.detalle.texto()).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text(Texto.t("resultado.otros"))
            }
            .headerProminence(.increased)
        }
        Section {
            NavigationLink {
                TodosLosDatosVista(documento: documento, analisis: analisis)
            } label: {
                Text(Texto.t("resultado.todos")).badge(documento.campos.count)
            }
            .accessibilityIdentifier(Identificadores.resultadoTodos)
        } footer: {
            if analisis == nil { Text(Texto.t("resultado.publicable.sinImagen")) }
        }
    }

    /// Lectura parcial: qué campos quedaron a medias o, si no hay ninguno, la primera rareza.
    static func aviso(_ documento: BCBPDocumento) -> String? {
        var nombres: [String] = []
        for campo in documento.campos where campo.estado == .parcial {
            let nombre = Formato.nombre(item: campo.item)
            if !nombres.contains(nombre) { nombres.append(nombre) }
        }
        if !nombres.isEmpty { return Texto.t("resultado.parcial", nombres.formatted(.list(type: .and).locale(Texto.region))) }
        return documento.avisos.first?.mensaje.texto()
    }
}

/// La foto de la tarjeta con un recuadro en cada dato sensible que se ve.
private struct FotoMarcada: View {
    let analisis: AnalisisTarjeta

    var body: some View {
        Image(decorative: analisis.imagen.cgImage, scale: 1)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    ForEach(analisis.zonas) { MarcaExpuesta(rect: $0.rect, en: proxy.size) }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .frame(maxHeight: 420)
            .frame(maxWidth: .infinity)
            .accessibilityElement()
            .accessibilityLabel(Texto.t("resultado.foto.a11y"))
            .accessibilityAddTraits(.isImage)
    }
}

/// Recuadro naranja sobre un dato a la vista.
struct MarcaExpuesta: View {
    private let marco: CGRect

    init(rect: CGRect, en tamano: CGSize) {
        marco = CGRect(
            x: rect.minX * tamano.width, y: rect.minY * tamano.height,
            width: rect.width * tamano.width, height: rect.height * tamano.height
        )
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(Color.expuesto.opacity(0.22))
            .strokeBorder(Color.expuesto, lineWidth: 1.5)
            .frame(width: marco.width, height: marco.height)
            .position(x: marco.midX, y: marco.midY)
    }
}

/// Un vuelo: aeropuertos en grande y, debajo, vuelo, fecha y asiento.
struct TramoVista: View {
    let tramo: BCBPTramo
    @Environment(\.dynamicTypeSize) private var tamano

    private var origen: String? { Aeropuertos.ciudad(tramo.origen) }
    private var destino: String? { Aeropuertos.ciudad(tramo.destino) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                aeropuerto(tramo.origen, origen, .leading)
                Spacer(minLength: 0)
                Image(systemName: "airplane").font(.title3).foregroundStyle(.tint)
                Spacer(minLength: 0)
                aeropuerto(tramo.destino, destino, .trailing)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Texto.t(
                "resultado.ruta.a11y",
                origen ?? Texto.deletreado(tramo.origen), destino ?? Texto.deletreado(tramo.destino)
            ))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(Identificadores.resultadoRuta)
            if tamano.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) { datos(.leading, .leading, .leading) }
            } else {
                HStack(alignment: .top, spacing: 12) { datos(.leading, .center, .trailing) }
            }
        }
        .padding(.vertical, 8)
    }

    private func aeropuerto(_ codigo: String, _ ciudad: String?, _ lado: HorizontalAlignment) -> some View {
        VStack(alignment: lado, spacing: 0) {
            Text(verbatim: codigo).font(.largeTitle.bold())
            if let ciudad { Text(ciudad).font(.subheadline).foregroundStyle(.secondary) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    @ViewBuilder
    private func datos(_ a: HorizontalAlignment, _ b: HorizontalAlignment, _ c: HorizontalAlignment) -> some View {
        dato("resultado.vuelo", Formato.vuelo(operadora: tramo.operadora, numero: tramo.vuelo), a, deletrear: true)
        dato("resultado.fecha", tramo.fechaDeducida.map(Formato.fechaLarga), b, nota: tramo.fechaDeducida != nil && tramo.anioDeducido)
        dato("resultado.asiento", tramo.asiento.flatMap(Formato.asiento), c, deletrear: true)
    }

    private func dato(
        _ clave: String, _ valor: String?, _ lado: HorizontalAlignment, deletrear: Bool = false, nota: Bool = false
    ) -> some View {
        VStack(alignment: lado, spacing: 2) {
            Text(Texto.t(clave)).font(.footnote).foregroundStyle(.secondary)
            Text(valor ?? Texto.t("comun.sinDato")).font(.headline)
            if nota { Text(Texto.t("comun.anioDeducido")).font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: lado, vertical: .top))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Texto.t(clave))
        .accessibilityValue(
            (valor.map { deletrear ? Texto.deletreado($0) : $0 } ?? Texto.t("comun.sinDato"))
                + (nota ? ", " + Texto.t("comun.anioDeducido") : "")
        )
    }
}

/// Los campos del código por secciones, con búsqueda, y el texto en bruto al final.
struct TodosLosDatosVista: View {
    let documento: BCBPDocumento
    let analisis: AnalisisTarjeta?
    @State private var busqueda = ""

    private struct Grupo: Identifiable {
        let seccion: BCBPSeccion
        let campos: [BCBPCampo]
        var id: String { seccion.rawValue }
    }

    private var grupos: [Grupo] {
        BCBPSeccion.allCases.map { seccion in
            Grupo(seccion: seccion, campos: documento.campos.filter { campo in
                campo.seccion == seccion && (busqueda.isEmpty
                    || Formato.nombre(item: campo.item).localizedStandardContains(busqueda)
                    || campo.valorLimpio.localizedStandardContains(busqueda))
            })
        }.filter { !$0.campos.isEmpty }
    }

    var body: some View {
        List {
            ForEach(grupos) { grupo in
                Section(Formato.nombre(grupo.seccion)) {
                    ForEach(grupo.campos) { campo in
                        NavigationLink {
                            DetalleCampoVista(campo: campo, documento: documento, analisis: analisis)
                        } label: {
                            FilaCampo(
                                campo: campo, tramo: documento.tramos.count > 1 ? campo.tramo : nil, conRiesgo: true
                            )
                        }
                    }
                }
            }
            if busqueda.isEmpty {
                Section(Texto.t("resultado.bruto")) { TextoBruto(texto: documento.textoBruto) }
            }
        }
        .headerProminence(.increased)
        .overlay {
            if grupos.isEmpty { ContentUnavailableView.search(text: busqueda) }
        }
        .searchable(text: $busqueda, prompt: Texto.t("resultado.buscar"))
        .autocorrectionDisabled()
        .navigationTitle(Texto.t("resultado.todos"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// «Tapar y compartir», si hay imagen que tapar.
struct BotonTapar: ViewModifier {
    let analisis: AnalisisTarjeta?
    @Binding var trabajo: TrabajoTapado?

    func body(content: Content) -> some View {
        if let analisis {
            content.barraInferior {
                Button { trabajo = TrabajoTapado(analisis) } label: {
                    EtiquetaAncha(titulo: Texto.t("resultado.publicable"))
                }
                .botonPrincipal()
                .accessibilityIdentifier(Identificadores.resultadoPublicable)
            }
        } else {
            content
        }
    }
}
