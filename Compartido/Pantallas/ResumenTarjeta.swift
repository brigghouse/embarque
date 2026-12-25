import CelosiaKit
import SwiftUI

/// Cabecera de una tarjeta leída: ruta, ciudades y, tras el perforado, vuelo, fecha y asiento.
struct CabeceraTarjeta: View {
    let tramo: BCBPTramo
    @ScaledMetric(relativeTo: .largeTitle) private var tamanoRuta: CGFloat
    @Environment(\.dynamicTypeSize) private var tamano

    init(tramo: BCBPTramo, ruta: CGFloat = 56) {
        self.tramo = tramo
        _tamanoRuta = ScaledMetric(wrappedValue: ruta, relativeTo: .largeTitle)
    }

    var body: some View {
        let origen = Aeropuertos.ciudad(tramo.origen)
        let destino = Aeropuertos.ciudad(tramo.destino)
        ResguardoPartido {
            VStack(alignment: .leading, spacing: Tema.Hueco.xxs) {
                RutaTexto(origen: tramo.origen, destino: tramo.destino, tamano: tamanoRuta)
                if origen != nil || destino != nil {
                    Text(Formato.ruta(origen ?? tramo.origen, destino ?? tramo.destino))
                        .font(Tema.Letra.nota)
                        .foregroundStyle(Tema.Tinte.tinta2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(Tema.Hueco.m)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Texto.t(
                "resultado.ruta.a11y",
                origen ?? Texto.deletreado(tramo.origen), destino ?? Texto.deletreado(tramo.destino)
            ))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(Identificadores.resultadoRuta)
        } matriz: {
            Group {
                if tamano.isAccessibilitySize {
                    columna
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: Tema.Hueco.s) {
                            vuelo
                            Spacer(minLength: 0)
                            fecha
                            Spacer(minLength: 0)
                            asiento
                        }
                        columna
                    }
                }
            }
            .padding(Tema.Hueco.m)
        }
    }

    private var columna: some View {
        VStack(alignment: .leading, spacing: Tema.Hueco.s) {
            vuelo
            fecha
            asiento
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var vuelo: some View {
        RotuloDato(
            rotulo: Texto.t("resultado.vuelo"), valor: Formato.vuelo(operadora: tramo.operadora, numero: tramo.vuelo),
            fuente: Tema.Letra.datoGrande, deletrear: true
        )
    }

    private var fecha: some View {
        RotuloDato(
            rotulo: Texto.t("resultado.fecha"), valor: tramo.fechaDeducida.map(Formato.fechaLarga),
            fuente: Tema.Letra.datoGrande,
            nota: tramo.fechaDeducida != nil && tramo.anioDeducido ? Texto.t("comun.anioDeducido") : nil
        )
    }

    private var asiento: some View {
        RotuloDato(
            rotulo: Texto.t("resultado.asiento"), valor: tramo.asiento.flatMap(Formato.asiento),
            fuente: Tema.Letra.datoGrande, deletrear: true
        )
    }
}

/// «MAD → LPA» en SF Pro comprimida, con la flecha más clara.
struct RutaTexto: View {
    let origen: String
    let destino: String
    let tamano: CGFloat

    var body: some View {
        HStack(spacing: tamano * 0.18) {
            Text(verbatim: origen)
            Text(verbatim: "→").foregroundStyle(Estilo.tinta3)
            Text(verbatim: destino)
        }
        .font(Tema.Letra.ruta(tamano))
        .foregroundStyle(Tema.Tinte.tinta)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

/// Los campos de un grupo (Identidad, Reserva...) en su resguardo. Técnicos va plegado.
struct GrupoCampos: View {
    let seccion: BCBPSeccion
    let campos: [BCBPCampo]
    let elegir: (BCBPCampo) -> Void
    @State private var abierto = false

    /// Campos únicos y los del tramo elegido.
    static func campos(de documento: BCBPDocumento, seccion: BCBPSeccion, tramo: Int?) -> [BCBPCampo] {
        documento.campos.filter { $0.seccion == seccion && ($0.tramo == nil || $0.tramo == tramo) }
    }

    var body: some View {
        if !campos.isEmpty {
            VStack(spacing: 0) {
                CabeceraGrupo(Formato.nombre(seccion), recuento: campos.count)
                Resguardo(relleno: 0) {
                    VStack(spacing: 0) {
                        if seccion == .tecnicos && !abierto {
                            Button {
                                withAnimation(Tema.Movimiento.normal) { abierto = true }
                            } label: {
                                Text(Texto.t("resultado.tecnicos.mostrar", campos.count))
                                    .font(Tema.Letra.subtitulo)
                                    .foregroundStyle(Estilo.persiana)
                                    .padding(.horizontal, Tema.Hueco.m)
                                    .frame(maxWidth: .infinity, minHeight: Tema.Forma.altoFila, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(EstiloFila())
                            .accessibilityIdentifier(Identificadores.resultadoTecnicos)
                        } else {
                            ForEach(Array(campos.enumerated()), id: \.element.id) { indice, campo in
                                if indice > 0 { Filete() }
                                FilaCampo(campo: campo) { elegir(campo) }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Aviso de lectura parcial: qué campos quedaron a medias o, si no hay ninguno, la primera rareza.
struct AvisoParcial: View {
    let documento: BCBPDocumento

    var body: some View {
        if let texto = Self.texto(documento) {
            Aviso(tipo: .aviso, texto: texto).padding(.top, Tema.Hueco.m)
        }
    }

    static func texto(_ documento: BCBPDocumento) -> String? {
        var nombres: [String] = []
        for campo in documento.campos where campo.estado == .parcial {
            let nombre = Formato.nombre(item: campo.item)
            if !nombres.contains(nombre) { nombres.append(nombre) }
        }
        if !nombres.isEmpty { return Texto.t("resultado.parcial", nombres.formatted(.list(type: .and))) }
        return documento.avisos.first?.mensaje.texto()
    }
}
