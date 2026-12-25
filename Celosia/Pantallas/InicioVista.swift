import CelosiaKit
import SwiftUI

/// Esqueleto de P2 (Inicio), todavía sin acciones. Demuestra que la app arranca, que enlaza con
/// `CelosiaKit` (decodifica la muestra A del plan) y que los textos salen en español y en inglés.
/// El aspecto definitivo lo fija `DISENO.md`; las acciones llegan con la tarea T7.
struct InicioVista: View {
    /// Muestra A del plan (persona y reserva inventadas).
    static let muestraA = "M1MUESTRA/ANA         ETRZ7K2 MADLPAXX 9041 045Y014C0027 000"

    private var rutaDeMuestra: String? {
        guard let tramo = try? BCBPDecodificador.decodificar(Self.muestraA).tramos.first else { return nil }
        return "\(tramo.origen) → \(tramo.destino)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("inicio.titulo")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(Identificadores.inicioTitulo)
            Text("inicio.lema")
                .font(.body)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier(Identificadores.inicioLema)
            if let rutaDeMuestra {
                Text("inicio.muestra \(rutaDeMuestra)")
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier(Identificadores.inicioMuestra)
            }
            Text("inicio.sinred")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(24)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(Identificadores.inicio)
    }
}

#Preview {
    InicioVista()
}
