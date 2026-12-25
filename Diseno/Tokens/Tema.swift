//  Tema.swift · Celosía
//  Tokens de diseño. Copiar tal cual a la app y a la extensión (mismo archivo en ambos targets),
//  junto con Colores.xcassets. Generado a mano por el Diseñador a partir de tokens.json.
//  AVISO: escrito en Linux, sin compilar. El Constructor lo compila en CI y corrige lo trivial
//  sin cambiar valores. Los valores mandan; ver equipos/embarque/DISENO.md.

import SwiftUI

enum Tema {

    // MARK: Color (nombres = colorsets de Colores.xcassets, con variante clara y oscura)
    enum Tinte {
        static let mostrador        = Color("mostrador")
        static let papel            = Color("papel")
        static let papelHundido     = Color("papelHundido")
        static let tinta            = Color("tinta")
        static let tinta2           = Color("tinta2")
        static let tinta3           = Color("tinta3")
        static let sobreTinta       = Color("sobreTinta")
        static let borde            = Color("borde")
        static let filete           = Color("filete")
        static let trama            = Color("trama")
        static let persiana         = Color("persiana")
        static let sobrePersiana    = Color("sobrePersiana")
        static let persianaSuave    = Color("persianaSuave")
        static let riesgoAlto       = Color("riesgoAlto")
        static let riesgoAltoSuave  = Color("riesgoAltoSuave")
        static let riesgoMedio      = Color("riesgoMedio")
        static let riesgoMedioSuave = Color("riesgoMedioSuave")
        static let riesgoBajo       = Color("riesgoBajo")
        /// Solo sobre la imagen de la tarjeta. No cambian con el modo.
        static let tapado           = Color("tapado")
        static let tapadoTrama      = Color("tapadoTrama")
        static let luz              = Color("luz")
    }

    // MARK: Espaciado (múltiplos de 4 pt)
    enum Hueco {
        static let xxs: CGFloat = 4
        static let xs:  CGFloat = 8
        static let s:   CGFloat = 12
        static let m:   CGFloat = 16
        static let l:   CGFloat = 20   // margen lateral de pantalla
        static let xl:  CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 48
    }

    // MARK: Forma
    enum Forma {
        static let radioResguardo: CGFloat = 14
        static let radioControl:   CGFloat = 12
        static let radioChip:      CGFloat = 6
        static let muesca:         CGFloat = 9     // radio de la muesca del perforado
        static let puntoPerforado: CGFloat = 3     // diámetro del punto
        static let pasoPerforado:  CGFloat = 9     // de centro a centro
        static let filete:         CGFloat = 1
        static let contorno:       CGFloat = 1.5
        static let altoBoton:      CGFloat = 54
        static let altoFila:       CGFloat = 60    // mínimo
        static let toque:          CGFloat = 44    // objetivo táctil mínimo
        static let pasoTrama:      CGFloat = 16    // distancia horizontal entre listones paralelos
        static let listonTrama:    CGFloat = 2
        static let rombo:          CGFloat = 12    // diagonal del rombo de riesgo y del medidor
    }

    // MARK: Tipografía (fuentes del sistema: SF Pro en anchos estándar, condensado y comprimido; SF Mono)
    enum Letra {
        /// «MAD → LPA». Usar con @ScaledMetric(relativeTo: .largeTitle) var t = 56 y minimumScaleFactor(0.5).
        static func ruta(_ t: CGFloat) -> Font { .system(size: t, weight: .heavy).width(.compressed) }
        static let titular   = Font.system(.largeTitle, weight: .bold).width(.condensed)
        static let titulo    = Font.system(.title2, weight: .bold).width(.condensed)
        static let subtitulo = Font.system(.headline)
        static let cuerpo    = Font.system(.body)
        static let nota      = Font.system(.subheadline)
        static let pie       = Font.system(.footnote)
        /// Siempre con .textCase(.uppercase) y .tracking(0.8)
        static let rotulo    = Font.system(.caption, weight: .semibold).width(.condensed)
        static let dato      = Font.system(.body, design: .monospaced, weight: .medium)
        static let datoGrande = Font.system(.title3, design: .monospaced, weight: .semibold)
        static let bruto     = Font.system(.footnote, design: .monospaced)
    }

    // MARK: Movimiento
    enum Movimiento {
        static let rapido  = Animation.easeOut(duration: 0.18)
        static let normal  = Animation.easeInOut(duration: 0.28)
        static let cierre  = Animation.easeInOut(duration: 0.36)   // la celosía que se cierra
        static let muelle  = Animation.spring(response: 0.32, dampingFraction: 0.86)
    }

    // MARK: Tapado (valores que usa el Renderizador sobre la imagen exportada, en píxeles de imagen)
    enum Tapado {
        static let rellenoHex = 0x0B0B0B
        static let tramaHex   = 0x2B2B2B
        /// Si el Verificador diera falsos positivos por la trama, poner a false: queda el relleno liso.
        static let tramaEnExportacion = true
        /// paso = max(12, ladoMenorDeLaImagen / 60); grosor = paso / 8; solo si el lado menor de la zona >= 3 * paso
        static func pasoTrama(ladoMenorImagen: CGFloat) -> CGFloat { max(12, ladoMenorImagen / 60) }
    }
}

// MARK: - Formas del rasgo visual

/// Celosía: listones a +45° y −45° que forman rombos. Usar: TramaCelosia().stroke(color, lineWidth: 2).clipped()
struct TramaCelosia: Shape {
    var paso: CGFloat = Tema.Forma.pasoTrama
    func path(in r: CGRect) -> Path {
        var p = Path()
        guard paso > 0 else { return p }
        let h = r.height
        var c = r.minX - h
        while c <= r.maxX + h {
            p.move(to: CGPoint(x: c, y: r.minY))            // x − y = c
            p.addLine(to: CGPoint(x: c + h, y: r.maxY))
            p.move(to: CGPoint(x: c + h, y: r.minY))        // x + y = c + h
            p.addLine(to: CGPoint(x: c, y: r.maxY))
            c += paso
        }
        return p
    }
}

/// Rombo inscrito en el rectángulo (riesgo, medidor, carga).
struct Rombo: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.midY))
        p.closeSubpath()
        return p
    }
}

/// Resguardo: rectángulo redondeado con dos muescas semicirculares (el perforado) a la altura `corte`.
/// `corte` se mide desde el borde superior. Si es nil, no hay muescas.
struct SiluetaResguardo: Shape {
    var corte: CGFloat? = nil
    var radio: CGFloat = Tema.Forma.radioResguardo
    var muesca: CGFloat = Tema.Forma.muesca
    func path(in r: CGRect) -> Path {
        guard let corte else { return Path(roundedRect: r, cornerRadius: radio, style: .continuous) }
        let R = min(radio, min(r.width, r.height) / 2)
        let y = r.minY + min(max(corte, R + muesca), r.height - R - muesca)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + R, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - R, y: r.minY))
        p.addArc(center: CGPoint(x: r.maxX - R, y: r.minY + R), radius: R, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: y - muesca))
        p.addArc(center: CGPoint(x: r.maxX, y: y), radius: muesca, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - R))
        p.addArc(center: CGPoint(x: r.maxX - R, y: r.maxY - R), radius: R, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX + R, y: r.maxY))
        p.addArc(center: CGPoint(x: r.minX + R, y: r.maxY - R), radius: R, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX, y: y + muesca))
        p.addArc(center: CGPoint(x: r.minX, y: y), radius: muesca, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + R))
        p.addArc(center: CGPoint(x: r.minX + R, y: r.minY + R), radius: R, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}
