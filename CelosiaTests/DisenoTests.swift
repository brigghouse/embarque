import SwiftUI
import UIKit
import XCTest
@testable import Celosia

/// Comprueba en el SDK real los símbolos, el color y las muestras.
final class DisenoTests: XCTestCase {
    func testLosSimbolosExistenEnElSDK() {
        let simbolos = [
            "airplane", "arrow.uturn.backward", "barcode", "barcode.viewfinder", "bookmark", "bookmark.fill", "camera",
            "checkmark", "checkmark.circle.fill", "doc.on.clipboard", "exclamationmark.triangle",
            "exclamationmark.triangle.fill", "eye.slash", "flashlight.off.fill", "flashlight.on.fill", "folder",
            "gearshape", "iphone", "lock.doc", "photo", "plus", "qrcode", "questionmark.circle.fill", "safari",
            "square.and.arrow.down", "square.and.arrow.up", "trash", "xmark"
        ]
        for simbolo in simbolos {
            XCTAssertNotNil(UIImage(systemName: simbolo), "Falta el símbolo \(simbolo)")
        }
    }

    func testElTinteEstaEnElCatalogoYElBotonSeLee() throws {
        for estilo in [UIUserInterfaceStyle.light, .dark] {
            let rasgos = UITraitCollection(userInterfaceStyle: estilo)
            XCTAssertNotNil(UIColor(named: "tinte", in: .main, compatibleWith: rasgos))
            let boton = try XCTUnwrap(UIColor(named: "tinteBoton", in: .main, compatibleWith: rasgos)).resolvedColor(with: rasgos)
            XCTAssertGreaterThanOrEqual(1.05 / (luminancia(boton) + 0.05), 4.5, "Blanco sobre el botón")
        }
    }

    private func luminancia(_ color: UIColor) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: nil)
        let lineal = [r, g, b].map { Double($0) <= 0.03928 ? Double($0) / 12.92 : pow((Double($0) + 0.055) / 1.055, 2.4) }
        return 0.2126 * lineal[0] + 0.7152 * lineal[1] + 0.0722 * lineal[2]
    }

    /// La bienvenida tapa la muestra con las cajas del fichero de las pruebas.
    func testLaMuestraDeLaBienvenidaTieneSusCajas() {
        XCTAssertGreaterThan(Muestra.todas[0].cajas().count, 8)
        XCTAssertNotNil(Muestra.todas[0].miniatura(lado: 600))
    }

    func testLasMuestrasVanEnElPaquete() {
        for (nombre, tipo) in [("muestras", "json"), ("tarjeta-A", "png"), ("tarjeta-A", "pdf"),
                               ("tarjeta-B-girada", "jpg"), ("codigo-D-datamatrix", "png")] {
            XCTAssertNotNil(Bundle.main.url(forResource: nombre, withExtension: tipo), "\(nombre).\(tipo)")
        }
    }
}
