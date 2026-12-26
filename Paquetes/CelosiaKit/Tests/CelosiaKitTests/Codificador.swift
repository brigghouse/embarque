@testable import CelosiaKit

/// Construye la cadena BCBP «M» de un documento. Calcula él mismo los tamaños (ítems 6, 10, 17 y
/// 29) a partir de los campos presentes; de cada campo solo usa `item` y `valorBruto`, nunca `rango`.
/// Solo para pruebas de ida y vuelta. Vive aquí, y no en el paquete, para que la app publicada no lleve código
/// que construya tarjetas de embarque.
enum BCBPCodificador {
    private static let unicos = Set(BCBPCampos.unicos.map(\.item))
    private static let repetidos = Set(BCBPCampos.repetidos.map(\.item))

    static func codificar(_ documento: BCBPDocumento) -> String {
        codificar(campos: documento.campos)
    }

    static func codificar(campos: [BCBPCampo]) -> String {
        var salida = ""
        for (indice, campo) in campos.enumerated() {
            guard campo.estado != .parcial else {
                salida += campo.valorBruto
                continue
            }
            let resto = campos[(indice + 1)...]
            switch campo.item {
            case 6:
                // Todo lo que sigue en el tramo, hasta el siguiente tramo o el bloque de seguridad.
                salida += hexadecimal(longitud(resto.prefix { $0.item != 7 && $0.item != 25 }))
            case 10:
                salida += hexadecimal(longitud(resto.prefix { unicos.contains($0.item) || $0.item == 0 }))
            case 17:
                salida += hexadecimal(longitud(resto.prefix { repetidos.contains($0.item) || $0.item == 0 }))
            case 29:
                if let datos = resto.first, datos.item == 30 {
                    salida += hexadecimal(datos.valorBruto.unicodeScalars.count)
                } else if esHexadecimal(campo.valorBruto) {
                    salida += "00"
                } else {
                    salida += campo.valorBruto
                }
            default:
                salida += campo.valorBruto
            }
        }
        return salida
    }

    private static func longitud(_ campos: ArraySlice<BCBPCampo>) -> Int {
        campos.reduce(0) { $0 + $1.valorBruto.unicodeScalars.count }
    }

    /// Dos dígitos hexadecimales en mayúsculas; los tamaños no pasan de 255.
    static func hexadecimal(_ valor: Int) -> String {
        let digitos = Array("0123456789ABCDEF")
        let acotado = max(0, min(255, valor))
        return String([digitos[acotado / 16], digitos[acotado % 16]])
    }

    private static func esHexadecimal(_ texto: String) -> Bool {
        texto.unicodeScalars.count == 2 && texto.unicodeScalars.allSatisfy {
            (48...57).contains($0.value) || (65...70).contains($0.value) || (97...102).contains($0.value)
        }
    }
}
