import SwiftUI

extension Color {
    /// El único color propio: enlaces, iconos e interruptores. Lo demás son colores del sistema.
    static let tinte = Color("tinte")
    /// Para el botón lleno: más oscuro en modo oscuro, para que el texto blanco se lea.
    static let tinteBoton = Color("tinteBoton")
    /// Datos a la vista o sin comprobar.
    static let expuesto = Color.orange
}
