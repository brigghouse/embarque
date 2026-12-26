import UIKit
import XCTest

/// Recorridos completos con las tarjetas ficticias. Cada paso deja una captura en el .xcresult.
@MainActor
final class RecorridoUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws { continueAfterFailure = false }

    private func arrancar(
        _ extra: [String] = [], idioma: String = "es", oscuro: Bool = false, letra: String? = nil
    ) {
        app = XCUIApplication()
        app.launchArguments = [
            "-pruebasUI", "-AppleLanguages", "(\(idioma))", "-AppleLocale", idioma == "es" ? "es_ES" : "en_GB"
        ] + extra
        if oscuro { app.launchArguments.append("-oscuro") }
        if let letra { app.launchArguments += ["-UIPreferredContentSizeCategoryName", letra] }
        app.launch()
    }

    private func captura(_ nombre: String) {
        let adjunto = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }

    private func elemento(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @discardableResult
    private func esperar(_ id: String, _ segundos: TimeInterval = 40) -> XCUIElement {
        let hallado = elemento(id)
        if !hallado.waitForExistence(timeout: segundos) {
            captura("fallo-\(id)")
            XCTFail("No aparece \(id)")
        }
        return hallado
    }

    /// Desplaza hasta que se pueda tocar. La zona inferior fija tapa el final de la pantalla.
    private func tocar(_ id: String) {
        let destino = elemento(id)
        _ = destino.waitForExistence(timeout: 5)
        // Las listas sueltan las filas que no se ven: se avanza poco a poco para no pasarse.
        for _ in 0..<12 where !destino.exists || !destino.isHittable || destino.frame.midY > app.frame.height * 0.78 {
            let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        esperar(id, 2).tap()
    }

    private func abrirMuestra(_ letra: String) {
        let destino = esperar("muestra.\(letra)")
        if esperar("inicio.muestras").frame.midY > app.frame.height * 0.75 { app.swipeUp(velocity: .slow) }
        for _ in 0..<6 where !destino.isHittable || destino.frame.midX > app.frame.width {
            elemento("inicio.muestras").swipeLeft(velocity: .slow)
        }
        destino.tap()
        esperar("resultado.ruta", 90)
    }

    private func atras() {
        // La última barra: con una hoja abierta, la primera es la de la pantalla de debajo.
        app.navigationBars.element(boundBy: app.navigationBars.count - 1).buttons.firstMatch.tap()
        sleep(1)
    }

    // MARK: Recorrido principal

    func testMuestraZonasQueRevelabaYExportar() {
        arrancar()
        esperar("inicio.titulo")
        captura("01-inicio")
        abrirMuestra("b")
        captura("02-resultado")
        XCTAssertTrue(elemento("resultado.altos").exists)

        tocar("campo.7")
        esperar("detalle.nombre")
        sleep(1)
        captura("03-detalle")
        app.swipeUp()
        esperar("detalle.consejo")
        captura("04-detalle-abajo")
        atras()

        esperar("resultado.ruta")
        app.swipeUp()
        captura("05-resultado-1")
        app.swipeUp()
        captura("05-resultado-2")
        tocar("resultado.todos")
        esperar("campo.11")
        sleep(1)
        captura("05-todos")
        atras()

        elemento("resultado.publicable").tap()
        esperar("editor.comprobar")
        captura("06-editor")
        XCTAssertTrue(elemento("zona.codigo").exists)
        XCTAssertTrue(elemento("zona.texto.7").exists, "El localizador impreso tiene que estar propuesto")

        elemento("editor.comprobar").tap()
        let veredicto = esperar("export.veredicto", 90)
        XCTAssertEqual(veredicto.label, "Nuestro lector ya no lee ningún código")
        sleep(2)
        captura("07-export-limpio")
        XCTAssertTrue(elemento("export.compartir").exists)
        app.swipeUp()
        captura("08-export-limpio-abajo")

        elemento("export.guardar").tap()
        let permitir = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons
            .matching(NSPredicate(format: "label IN {'Allow', 'Permitir', 'OK'}")).firstMatch
        if permitir.waitForExistence(timeout: 10) {
            captura("09-permiso-fotos")
            permitir.tap()
        }
        XCTAssertTrue(app.buttons["Guardada en Fotos"].waitForExistence(timeout: 15))
        captura("09-guardada")

        elemento("export.compartir").tap()
        sleep(3)
        captura("09-hoja-compartir")
    }

    /// Si el lector no pudo mirar la imagen, no puede parecer «limpio» ni dejar compartir.
    func testSinComprobarNoSePareceALimpio() {
        arrancar(["-comprobacionFallida"])
        abrirMuestra("a")
        elemento("resultado.publicable").tap()
        esperar("editor.comprobar").tap()
        XCTAssertEqual(esperar("export.veredicto", 90).label, "No hemos podido comprobar la imagen")
        XCTAssertFalse(elemento("export.compartir").exists)
        XCTAssertFalse(elemento("export.guardar").exists)
        sleep(1)
        captura("15-export-sin-comprobar")
        elemento("export.repetir").tap()
        XCTAssertTrue(app.staticTexts["Nuestro lector ya no lee ningún código"].waitForExistence(timeout: 90))
        XCTAssertTrue(elemento("export.compartir").waitForExistence(timeout: 5))
    }

    func testSiSeDestapaElCodigoNoDejaCompartir() {
        arrancar()
        abrirMuestra("a")
        elemento("resultado.publicable").tap()
        let interruptor = esperar("zona.codigo")
        interruptor.switches.firstMatch.exists ? interruptor.switches.firstMatch.tap() : interruptor.tap()
        captura("10-editor-codigo-destapado")
        elemento("editor.comprobar").tap()
        XCTAssertEqual(esperar("export.veredicto", 90).label, "Aún se lee un código: tapa esta zona")
        XCTAssertFalse(elemento("export.compartir").exists)
        XCTAssertFalse(elemento("export.guardar").exists)
        captura("11-export-queda-codigo")

        XCTAssertFalse(elemento("export.igual").exists, "Con un código legible no hay forma de exportar")

        elemento("export.volver").tap()
        esperar("editor.comprobar")
        captura("13-editor-vuelta")
        elemento("editor.comprobar").tap()
        sleep(1)
        let limpio = app.staticTexts["Nuestro lector ya no lee ningún código"]
        XCTAssertTrue(limpio.waitForExistence(timeout: 90))
        captura("14-export-tras-tapar")
    }

    func testEditorAnadeMueveQuitaYDeshace() {
        arrancar()
        abrirMuestra("c")
        captura("20-resultado-dos-tramos")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "resultado.ruta").count, 2, "Un vuelo por tramo")
        elemento("resultado.publicable").tap()
        let lienzo = esperar("editor.lienzo")
        let a = lienzo.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.48))
        let b = lienzo.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.56))
        a.press(forDuration: 0.05, thenDragTo: b)
        XCTAssertTrue(esperar("zona.manual", 10).exists, "Arrastrar tiene que crear una zona")
        captura("21-editor-zona-nueva")
        let centro = lienzo.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.52))
        centro.press(forDuration: 0.05, thenDragTo: lienzo.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.7)))
        captura("22-editor-zona-movida")
        lienzo.pinch(withScale: 2.5, velocity: 2)
        captura("23-editor-ampliado")
        tocarQuitar()
        XCTAssertFalse(elemento("zona.manual").exists)
        elemento("editor.deshacer").tap()
        XCTAssertTrue(elemento("zona.manual").waitForExistence(timeout: 5))
        captura("24-editor-deshecho")
    }

    private func tocarQuitar() {
        let quitar = esperar("editor.quitar", 10)
        if !quitar.isHittable { app.scrollViews.firstMatch.swipeUp() }
        quitar.tap()
    }

    // MARK: Otras entradas

    func testPegarElTexto() {
        arrancar()
        tocar("inicio.pegar")
        let campo = esperar("pegar.campo")
        captura("30-pegar-vacio")
        campo.tap()
        campo.typeText("M1CORTO")
        sleep(1)
        captura("31-pegar-error-teclado")
        app.buttons["Hecho"].firstMatch.tap()
        sleep(1)
        captura("32-pegar-error")
        XCTAssertFalse(app.buttons["pegar.seguir"].isEnabled)

        UIPasteboard.general.string = "M1MUESTRA/ANA         ETRZ7K2 MADLPAXX 9041 045Y014C0027 000"
        app.buttons.matching(NSPredicate(format: "label IN {'Pegar', 'Paste'}")).firstMatch.tap()
        let seguir = app.buttons["pegar.seguir"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: seguir)
        waitForExpectations(timeout: 10)
        captura("33-pegar-valido")
        seguir.tap()
        XCTAssertEqual(esperar("resultado.ruta").label, "De Madrid a Gran Canaria")
        XCTAssertFalse(elemento("resultado.publicable").exists, "Sin imagen no hay nada que tapar")
        captura("34-resultado-sin-imagen")
    }

    func testErroresDeLecturaYTaparAMano() {
        arrancar(["-importar", "qr-web.png"])
        esperar("fallo.tapar", 90)
        captura("40-error-no-es-tarjeta")
        arrancar(["-importar", "sin-codigo.png"])
        esperar("fallo.tapar", 90)
        captura("41-error-sin-codigo")
        elemento("fallo.tapar").tap()
        esperar("editor.nueva").tap()
        captura("42-tapar-a-mano")
        elemento("editor.comprobar").tap()
        esperar("export.veredicto", 90)
        captura("43-export-sin-tarjeta")
        XCTAssertFalse(elemento("export.compartir").exists, "Sin leer la tarjeta hace falta confirmarlo")
        elemento("export.igual").tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10))
        captura("43-export-confirmar")
        app.alerts.buttons["Exportar de todos modos"].tap()
        XCTAssertTrue(elemento("export.compartir").waitForExistence(timeout: 10))
    }

    func testImportarPDF() {
        arrancar(["-importar", "tarjeta-A.pdf"])
        esperar("resultado.ruta", 90)
        captura("44-pdf")
    }

    /// La captura del conmutador de apps no puede enseñar la tarjeta.
    func testElConmutadorNoEnsenaLaTarjeta() {
        arrancar()
        abrirMuestra("b")
        let sistema = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let abajo = sistema.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.998))
        let medio = sistema.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        abajo.press(forDuration: 0.1, thenDragTo: medio, withVelocity: .slow, thenHoldForDuration: 1)
        sleep(2)
        captura("45-conmutador")
        app.activate()
        XCTAssertTrue(elemento("resultado.ruta").waitForExistence(timeout: 20))
        captura("46-de-vuelta")
    }

    // MARK: Bienvenida, historial y ajustes

    func testBienvenidaHistorialYAjustes() {
        arrancar(["-conBienvenida"])
        let seguir = esperar("bienvenida.seguir")
        sleep(3)
        captura("50-bienvenida")
        seguir.tap()
        tocar("inicio.historial")
        sleep(1)
        captura("51-historial-vacio")
        atras()
        app.swipeDown()
        abrirMuestra("c")
        elemento("resultado.guardar").tap()
        captura("52-guardado")
        atras()
        tocar("inicio.historial")
        esperar("vuelo")
        sleep(1)
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "vuelo").count, 2)
        captura("53-historial")
        atras()

        esperar("inicio.ajustes").tap()
        esperar("ajustes.borrarDatos")
        sleep(1)
        captura("54-ajustes")
        elemento("ajustes.limites").tap()
        sleep(1)
        captura("54-limites")
        atras()
        esperar("ajustes.privacidad").tap()
        sleep(1)
        captura("55-privacidad")
        atras()
        esperar("ajustes.licencias").tap()
        sleep(1)
        captura("56-licencias")
        atras()
        app.swipeUp()
        XCTAssertTrue(esperar("ajustes.web.privacidad").isHittable, "La política tiene que abrirse desde la app")
        captura("57-ajustes-web")
        app.swipeDown()
        esperar("ajustes.borrarDatos").tap()
        app.alerts.buttons["Borrar todos los datos"].tap()
        esperar("bienvenida.seguir").tap()
        tocar("inicio.historial")
        XCTAssertTrue(app.staticTexts["Ningún vuelo guardado"].waitForExistence(timeout: 10))
    }

    // MARK: Inglés, oscuro y letra grande

    func testInglesOscuro() {
        arrancar(idioma: "en", oscuro: true)
        XCTAssertEqual(esperar("inicio.titulo").label, "See what your boarding pass holds and cover it before you share it.")
        captura("60-en-inicio")
        abrirMuestra("d")
        captura("61-en-resultado")
        tocar("campo.7")
        esperar("detalle.nombre")
        sleep(1)
        captura("61-en-detalle")
        atras()
        elemento("resultado.publicable").tap()
        esperar("editor.comprobar")
        captura("62-en-editor")
        elemento("editor.comprobar").tap()
        XCTAssertEqual(esperar("export.veredicto", 90).label, "Our reader can no longer read any code")
        sleep(2)
        captura("63-en-export")
    }

    func testLetraGrande() {
        arrancar(letra: "UICTContentSizeCategoryAccessibilityL")
        esperar("inicio.titulo")
        captura("70-ax-inicio")
        abrirMuestra("b")
        captura("71-ax-resultado")
        app.swipeUp()
        captura("72-ax-campos")
        elemento("resultado.publicable").tap()
        esperar("editor.comprobar")
        captura("73-ax-editor")
        elemento("editor.comprobar").tap()
        esperar("export.veredicto", 90)
        sleep(2)
        captura("74-ax-export")
    }

    // MARK: Capturas de la tienda

    /// Solo desde `capturas.yml`: en la integración continua no aportan nada y ocupan un Mac.
    private func soloParaLaTienda() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CAPTURAS_TIENDA"] == "1", "Solo para la ficha")
    }

    func testTiendaEspanol() throws {
        try soloParaLaTienda()
        capturasDeTienda("tienda-es", idioma: "es")
    }

    func testTiendaIngles() throws {
        try soloParaLaTienda()
        capturasDeTienda("tienda-en", idioma: "en")
    }

    private func capturasDeTienda(_ prefijo: String, idioma: String) {
        arrancar(idioma: idioma)
        esperar("inicio.titulo")
        sleep(2)
        captura(prefijo + "-5-inicio")
        abrirMuestra("b")
        sleep(1)
        captura(prefijo + "-1-resultado")
        tocar("campo.7")
        // Recién arrancado, el simulador grande pierde a veces el primer toque.
        if !elemento("detalle.nombre").waitForExistence(timeout: 15) { elemento("campo.7").tap() }
        esperar("detalle.nombre")
        sleep(1)
        captura(prefijo + "-2-detalle")
        atras()
        esperar("resultado.publicable").tap()
        esperar("editor.comprobar")
        sleep(1)
        captura(prefijo + "-3-editor")
        elemento("editor.comprobar").tap()
        XCTAssertTrue(esperar("export.compartir", 120).exists)
        sleep(2)
        captura(prefijo + "-4-comprobacion")
    }

    // MARK: Extensión de compartir

    /// El título de Inicio también dice «Celosía»: vale el de la hoja, que está más abajo.
    private func iconoEnLaHoja() -> XCUIElement? {
        let candidatos = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Celosía'"))
        for _ in 0..<8 {
            for indice in 0..<candidatos.count {
                let candidato = candidatos.element(boundBy: indice)
                guard candidato.exists, candidato.elementType != .application else { continue }
                let marco = candidato.frame
                if marco.minY > app.frame.height * 0.4, marco.height < 200, candidato.isHittable { return candidato }
            }
            sleep(2)
        }
        return nil
    }

    /// Abre la hoja del sistema con una tarjeta ficticia y entra en la extensión de verdad.
    func testLaExtensionLeeLoCompartido() throws {
        arrancar(["-compartir", "tarjeta-B.png"])
        sleep(6)
        captura("80-hoja-del-sistema")
        guard let icono = iconoEnLaHoja() else {
            throw XCTSkip("La hoja del sistema no enseña la extensión en este simulador")
        }
        icono.tap()
        let publicable = app.buttons["Tapar y compartir"].firstMatch
        let leida = publicable.waitForExistence(timeout: 90)
        captura("81-extension")
        guard leida else { return XCTFail("La extensión no ha leído la tarjeta") }
        publicable.tap()
        sleep(3)
        captura("82-extension-editor")
        app.buttons["Comprobar"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Nuestro lector ya no lee ningún código"].waitForExistence(timeout: 90))
        sleep(1)
        captura("83-extension-export")
        app.buttons["Hecho"].firstMatch.tap()
        XCTAssertFalse(app.staticTexts["Nuestro lector ya no lee ningún código"].waitForExistence(timeout: 3))
    }
}
