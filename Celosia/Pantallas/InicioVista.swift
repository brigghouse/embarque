import CelosiaKit
import SwiftUI

/// Esqueleto de P2 (Inicio), todavía sin acciones. Demuestra que la app arranca, que enlaza con
/// `CelosiaKit` (decodifica la muestra A del plan) y que los textos salen en español y en inglés.
/// Usa los tokens de `Compartido/Tema.swift`, pero la pantalla de `DISENO.md` y sus acciones
/// llegan con la tarea T7.
struct InicioVista: View {
    private var rutaDeMuestra: String? {
        guard let tramo = try? BCBPDecodificador.decodificar(TextoDeMuestra.a).tramos.first else { return nil }
        return "\(tramo.origen) → \(tramo.destino)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("inicio.titulo")
                .font(Tema.Letra.titular)
                .foregroundStyle(Tema.Tinte.tinta)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(Identificadores.inicioTitulo)
            Text("inicio.lema")
                .font(Tema.Letra.cuerpo)
                .foregroundStyle(Tema.Tinte.tinta2)
                .accessibilityIdentifier(Identificadores.inicioLema)
            if let rutaDeMuestra {
                Text("inicio.muestra \(rutaDeMuestra)")
                    .font(Tema.Letra.bruto)
                    .foregroundStyle(Tema.Tinte.tinta2)
                    .accessibilityIdentifier(Identificadores.inicioMuestra)
            }
            Text("inicio.sinred")
                .font(Tema.Letra.pie)
                .foregroundStyle(Tema.Tinte.tinta3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(Tema.Hueco.xl)
        .background(Tema.Tinte.mostrador)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(Identificadores.inicio)
    }
}

#Preview {
    InicioVista()
}
