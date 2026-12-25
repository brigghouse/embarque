import XCTest

final class InicioUITests: XCTestCase {
    @MainActor
    private func arrancar(idioma: String, region: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(idioma))", "-AppleLocale", region]
        app.launch()
        return app
    }

    @MainActor
    func testArrancaEnEspanolYMuestraCelosia() {
        let app = arrancar(idioma: "es", region: "es_ES")
        let titulo = app.staticTexts["inicio.titulo"]
        XCTAssertTrue(titulo.waitForExistence(timeout: 30), "No aparece el título de inicio")
        XCTAssertEqual(titulo.label, "Celosía")
        XCTAssertEqual(
            app.staticTexts["inicio.lema"].label,
            "Mira qué lleva tu tarjeta de embarque antes de publicarla."
        )
        // La app enlaza con CelosiaKit: la muestra A se decodifica como MAD → LPA.
        XCTAssertTrue(app.staticTexts["inicio.muestra"].label.contains("MAD → LPA"))
    }

    @MainActor
    func testArrancaEnInglesYMuestraCelosia() {
        let app = arrancar(idioma: "en", region: "en_GB")
        let titulo = app.staticTexts["inicio.titulo"]
        XCTAssertTrue(titulo.waitForExistence(timeout: 30), "No aparece el título de inicio")
        XCTAssertEqual(titulo.label, "Celosía")
        XCTAssertEqual(
            app.staticTexts["inicio.lema"].label,
            "See what your boarding pass carries before you post it."
        )
    }
}
