import SwiftUI
import UIKit
import XCTest
@testable import Celosia

/// Comprueba en el SDK real lo que el diseño dejó sin verificar: símbolos y colores.
final class DisenoTests: XCTestCase {
    /// Símbolos principales de la sección 7 de DISENO.md.
    func testLosSimbolosDelDisenoExistenEnElSDK() {
        let simbolos = [
            "barcode.viewfinder", "photo", "doc", "doc.on.clipboard", "clock.arrow.circlepath",
            "gearshape", "flashlight.on.fill", "flashlight.off.fill", "xmark", "arrow.uturn.backward",
            "plus.rectangle", "trash", "square.and.arrow.up", "square.and.arrow.down",
            "chevron.left.forwardslash.chevron.right"
        ]
        for simbolo in simbolos {
            XCTAssertNotNil(UIImage(systemName: simbolo), "Falta el símbolo \(simbolo)")
        }
    }

    /// Los 21 colores de Tema.Tinte están en el catálogo que se empaqueta con la app.
    func testLosColoresDelTemaEstanEnElCatalogo() {
        let colores = [
            "mostrador", "papel", "papelHundido", "tinta", "tinta2", "tinta3", "sobreTinta", "borde",
            "filete", "trama", "persiana", "sobrePersiana", "persianaSuave", "riesgoAlto",
            "riesgoAltoSuave", "riesgoMedio", "riesgoMedioSuave", "riesgoBajo", "tapado",
            "tapadoTrama", "luz"
        ]
        XCTAssertEqual(colores.count, 21)
        for color in colores {
            XCTAssertNotNil(UIColor(named: color, in: .main, compatibleWith: nil), "Falta el color \(color)")
        }
    }

    func testLasMuestrasVanEnElPaquete() {
        for (nombre, tipo) in [("muestras", "json"), ("tarjeta-A", "png"), ("tarjeta-A", "pdf"),
                               ("tarjeta-B-girada", "jpg"), ("codigo-D-datamatrix", "png")] {
            XCTAssertNotNil(Bundle.main.url(forResource: nombre, withExtension: tipo), "\(nombre).\(tipo)")
        }
    }
}
