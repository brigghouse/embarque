import CelosiaKit
import SwiftUI

@main
struct CelosiaApp: App {
    @State private var historial: Historial

    init() {
        if Lanzamiento.pruebas {
            Ajustes.borrarTodo()
            UserDefaults.standard.set(!Lanzamiento.conBienvenida, forKey: Ajustes.bienvenidaVista)
        }
        // Restos de una exportación que se cerró a medias.
        Publicador.borrarTemporales()
        Persiana.compartida.vigilar()
        _historial = State(initialValue: Historial(enMemoria: Lanzamiento.pruebas))
    }

    var body: some Scene {
        WindowGroup {
            RaizVista()
                .environment(historial)
                .tint(.tinte)
                .preferredColorScheme(Lanzamiento.oscuro ? .dark : nil)
        }
    }
}

/// Bienvenida la primera vez (y tras «Borrar todos los datos»); después, Inicio.
struct RaizVista: View {
    @AppStorage(Ajustes.bienvenidaVista) private var bienvenidaVista = false

    var body: some View {
        if bienvenidaVista {
            InicioVista()
        } else {
            BienvenidaVista { withAnimation { bienvenidaVista = true } }
        }
    }
}
