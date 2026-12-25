import XCTest
@testable import Celosia

final class ArranqueTests: XCTestCase {
    func testLaMuestraDeInicioMideLoQueDiceElPlan() {
        // Los espacios cuentan: un editor que los recorte rompería la muestra.
        XCTAssertEqual(InicioVista.muestraA.count, 60)
    }

    func testLosIdentificadoresDeInicioSonDistintos() {
        let todos = [
            Identificadores.inicio, Identificadores.inicioTitulo,
            Identificadores.inicioLema, Identificadores.inicioMuestra
        ]
        XCTAssertEqual(Set(todos).count, todos.count)
    }
}
