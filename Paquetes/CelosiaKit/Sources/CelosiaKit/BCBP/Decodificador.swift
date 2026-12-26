import Foundation

/// Decodificador del formato IATA BCBP «M» (tarjetas de embarque con código de barras).
///
/// No se bifurca por versión: se guía por los tamaños declarados (ítems 6, 10 y 17). Los bloques
/// pueden venir truncados; un campo que no cabe entero se entrega como `.parcial`.
/// Solo lanza `BCBPError`; nunca accede fuera del texto.
public enum BCBPDecodificador {
    /// Decodifica y además deduce la fecha de cada tramo respecto a `referencia` (hoy, o la fecha
    /// de la foto si se conoce). Ver `BCBPFechas`.
    public static func decodificar(_ texto: String, referencia: Date) throws -> BCBPDocumento {
        BCBPFechas.completar(try decodificar(texto), referencia: referencia)
    }

    static let longitudMaxima = 4096

    /// `true` si el texto parece una tarjeta de embarque (se decodifica sin error).
    public static func esTarjeta(_ texto: String) -> Bool {
        (try? decodificar(texto)) != nil
    }

    public static func decodificar(_ texto: String) throws -> BCBPDocumento {
        // El mayor texto posible (cuatro tramos con todos los bloques llenos) no llega a 1500 caracteres.
        guard texto.unicodeScalars.prefix(longitudMaxima + 1).count <= longitudMaxima else {
            throw BCBPError.demasiadoLargo
        }
        var escalares = Array(texto.unicodeScalars)
        while let ultimo = escalares.last, ultimo == "\n" || ultimo == "\r" {
            escalares.removeLast()
        }
        guard escalares.contains(where: { !esBlanco($0) }) else { throw BCBPError.vacio }

        let formato = escalares[0]
        guard formato == "M" || formato == "m" else { throw BCBPError.formatoNoM(Character(formato)) }
        guard escalares.count >= BCBPCampos.longitudMinima else {
            throw BCBPError.demasiadoCorto(escalares.count)
        }
        guard let numeroTramos = digito(escalares[1]), (1...4).contains(numeroTramos) else {
            throw BCBPError.tramosInvalidos
        }

        var lector = Lector(escalares: escalares)
        let total = escalares.count

        let noASCII = escalares.indices.filter { escalares[$0].value < 32 || escalares[$0].value > 126 }
        if !noASCII.isEmpty {
            lector.avisos.append(.caracteresNoASCII(posiciones: noASCII))
        }
        if escalares[0..<BCBPCampos.longitudMinima].contains(where: { $0.value >= 97 && $0.value <= 122 }) {
            lector.avisos.append(.minusculas)
        }

        // Cabecera.
        for definicion in BCBPCampos.cabecera {
            lector.leer(definicion, limite: total, tramo: nil)
        }
        let campoNombre = lector.campos[2]
        let partesNombre = campoNombre.valorLimpio.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
        let apellido = partesNombre.first.map { String($0).trimmingSpaces() }.flatMap { $0.isEmpty ? nil : $0 }
        let nombrePila = partesNombre.count > 1
            ? Optional(String(partesNombre[1]).trimmingSpaces()).flatMap { $0.isEmpty ? nil : $0 }
            : nil

        var version: Int?
        var tramos: [BCBPTramo] = []

        for indice in 1...numeroTramos {
            guard total >= lector.posicion + BCBPCampos.longitudObligatoriosTramo else {
                throw BCBPError.demasiadoCorto(total)
            }
            let primerCampoDelTramo = lector.campos.count
            for definicion in BCBPCampos.obligatorios {
                lector.leer(definicion, limite: total, tramo: indice)
            }

            let posicionTamano = lector.posicion
            guard let tamano = lector.hexadecimal(en: posicionTamano, limite: total) else {
                throw BCBPError.tamanoNoHexadecimal(posicion: posicionTamano)
            }
            lector.leer(BCBPCampos.tamanoBloqueVariable, limite: total, tramo: indice)
            let finBloque = lector.posicion + tamano
            guard finBloque <= total else {
                throw BCBPError.tamanoExcedeTexto(posicion: posicionTamano)
            }

            var opaco = false
            if indice == 1, lector.posicion < finBloque {
                if escalares[lector.posicion] == ">" {
                    lector.leer(BCBPCampos.inicioVersion, limite: finBloque, tramo: nil)
                    if let campoVersion = lector.leer(BCBPCampos.numeroVersion, limite: finBloque, tramo: nil) {
                        version = campoVersion.valorBruto.unicodeScalars.first.flatMap(digito)
                    }
                    if lector.posicion + 2 <= finBloque {
                        if let tamanoUnico = lector.hexadecimal(en: lector.posicion, limite: finBloque) {
                            lector.leerBloque(
                                cabecera: BCBPCampos.tamanoBloqueUnico, tamano: tamanoUnico,
                                campos: BCBPCampos.unicos, finBloque: finBloque, tramo: nil
                            )
                        } else {
                            lector.avisos.append(.tamanoIncoherente(item: 10, posicion: lector.posicion))
                            opaco = true
                        }
                    } else if lector.posicion < finBloque {
                        lector.leer(BCBPCampos.tamanoBloqueUnico, limite: finBloque, tramo: nil)
                        opaco = true
                    }
                } else {
                    lector.avisos.append(.sinMarcaDeVersion(posicion: lector.posicion))
                    opaco = true
                }
            }

            if !opaco, lector.posicion + 2 <= finBloque {
                if let tamanoRepetido = lector.hexadecimal(en: lector.posicion, limite: finBloque) {
                    lector.leerBloque(
                        cabecera: BCBPCampos.tamanoBloqueRepetido, tamano: tamanoRepetido,
                        campos: BCBPCampos.repetidos, finBloque: finBloque, tramo: indice
                    )
                } else {
                    lector.avisos.append(.tamanoIncoherente(item: 17, posicion: lector.posicion))
                }
            }

            if lector.posicion < finBloque {
                lector.leer(BCBPCampos.usoAerolinea, tamano: finBloque - lector.posicion, limite: finBloque, tramo: indice)
            }

            let tramo = construirTramo(indice: indice, campos: lector.campos[primerCampoDelTramo...], avisos: &lector.avisos)
            tramos.append(tramo)
        }

        // Seguridad, o lo que sobre.
        var seguridad: BCBPSeguridad?
        if lector.posicion < total {
            if escalares[lector.posicion] == "^" {
                lector.leer(BCBPCampos.inicioSeguridad, limite: total, tramo: nil)
                let tipo = lector.leer(BCBPCampos.tipoSeguridad, limite: total, tramo: nil)
                let declarado = lector.hexadecimal(en: lector.posicion, limite: total)
                lector.leer(BCBPCampos.longitudSeguridad, limite: total, tramo: nil)
                var datos = ""
                if let declarado {
                    let real = min(declarado, total - lector.posicion)
                    if real > 0,
                       let campo = lector.leer(BCBPCampos.datosSeguridad, tamano: real, limite: total, tramo: nil) {
                        datos = campo.valorBruto
                    }
                    if real < declarado {
                        lector.avisos.append(.seguridadIncompleta(declarado: declarado, real: real))
                    }
                } else {
                    lector.avisos.append(.seguridadIncompleta(declarado: nil, real: total - lector.posicion))
                }
                seguridad = BCBPSeguridad(
                    tipo: tipo?.valorBruto.first,
                    longitudDeclarada: declarado,
                    datos: datos
                )
            }
            if lector.posicion < total {
                lector.avisos.append(.datosSobrantes(rango: lector.posicion..<total))
            }
        }

        return BCBPDocumento(
            textoBruto: String(String.UnicodeScalarView(escalares)),
            nombre: campoNombre.valorLimpio,
            apellido: apellido,
            nombrePila: nombrePila,
            billeteElectronico: lector.campos[3].valorBruto.first ?? " ",
            version: version,
            tramos: tramos,
            seguridad: seguridad,
            campos: lector.campos,
            avisos: lector.avisos
        )
    }

    private static func construirTramo(
        indice: Int, campos: ArraySlice<BCBPCampo>, avisos: inout [BCBPAviso]
    ) -> BCBPTramo {
        func campo(_ item: Int) -> BCBPCampo? {
            campos.first { $0.item == item && $0.tramo == indice }
        }
        func limpio(_ item: Int) -> String { campo(item)?.valorLimpio ?? "" }
        func opcional(_ item: Int) -> String? {
            guard let valor = campo(item)?.valorLimpio, !valor.isEmpty else { return nil }
            return valor
        }
        func caracter(_ item: Int) -> Character? {
            guard let valor = campo(item)?.valorBruto.first, valor != " " else { return nil }
            return valor
        }

        var diaJuliano: Int?
        let textoDia = limpio(46)
        if !textoDia.isEmpty {
            if textoDia.unicodeScalars.allSatisfy({ digito($0) != nil }),
               let dia = Int(textoDia), (1...366).contains(dia) {
                diaJuliano = dia
            } else {
                avisos.append(.diaJulianoInvalido(tramo: indice))
            }
        }

        return BCBPTramo(
            indice: indice,
            localizador: limpio(7),
            origen: limpio(26),
            destino: limpio(38),
            operadora: limpio(42),
            vuelo: limpio(43),
            diaJuliano: diaJuliano,
            fechaDeducida: nil,
            anioDeducido: false,
            cabina: campo(71)?.valorBruto.first ?? " ",
            asiento: opcional(104),
            secuencia: opcional(107),
            estado: campo(113)?.valorBruto.first ?? " ",
            comercializadora: opcional(19),
            aerolineaViajeroFrecuente: opcional(20),
            viajeroFrecuente: opcional(236),
            codigoNumericoAerolinea: opcional(142),
            numeroDocumento: opcional(143),
            franquicia: opcional(118),
            viaRapida: caracter(254),
            usoAerolinea: campo(4)?.valorBruto
        )
    }
}

// MARK: - Lectura con cursor

private struct Lector {
    let escalares: [Unicode.Scalar]
    var posicion = 0
    var campos: [BCBPCampo] = []
    var avisos: [BCBPAviso] = []

    init(escalares: [Unicode.Scalar]) {
        self.escalares = escalares
    }

    /// Lee un campo desde `posicion` sin pasar de `limite`. Si no queda nada devuelve `nil`;
    /// si queda menos que el tamaño del campo lo entrega como parcial.
    @discardableResult
    mutating func leer(
        _ definicion: BCBPDefinicionCampo, tamano: Int? = nil, limite: Int, tramo: Int?
    ) -> BCBPCampo? {
        let limiteReal = min(limite, escalares.count)
        let pedido = tamano ?? definicion.tamano ?? 0
        guard posicion < limiteReal, pedido > 0 else { return nil }
        let fin = min(posicion + pedido, limiteReal)
        let parcial = fin - posicion < pedido
        let bruto = String(String.UnicodeScalarView(escalares[posicion..<fin]))
        let limpio = bruto.trimmingSpaces()
        let campo = BCBPCampo(
            item: definicion.item,
            tramo: tramo,
            rango: posicion..<fin,
            valorBruto: bruto,
            valorLimpio: limpio,
            estado: parcial ? .parcial : (limpio.isEmpty ? .vacio : .completo),
            riesgo: definicion.riesgo,
            seccion: definicion.seccion
        )
        if parcial {
            avisos.append(.campoParcial(item: definicion.item, tramo: tramo))
        }
        campos.append(campo)
        posicion = fin
        return campo
    }

    /// Lee un bloque interior: su campo de tamaño (ítems 10 o 17) y los campos que quepan.
    mutating func leerBloque(
        cabecera: BCBPDefinicionCampo, tamano: Int, campos definiciones: [BCBPDefinicionCampo],
        finBloque: Int, tramo: Int?
    ) {
        let posicionTamano = posicion
        leer(cabecera, limite: finBloque, tramo: tramo)
        var fin = posicion + tamano
        if fin > finBloque {
            avisos.append(.tamanoIncoherente(item: cabecera.item, posicion: posicionTamano))
            fin = finBloque
        }
        for definicion in definiciones {
            leer(definicion, limite: fin, tramo: tramo)
        }
        if posicion < fin {
            // Una versión posterior del formato añadió campos: se conservan en bruto, como opacos.
            avisos.append(.datosDesconocidos(rango: posicion..<fin))
            leer(BCBPCampos.desconocido, tamano: fin - posicion, limite: fin, tramo: tramo)
        }
    }

    /// Dos dígitos hexadecimales en `posicion`, sin pasar de `limite`.
    func hexadecimal(en posicion: Int, limite: Int) -> Int? {
        guard posicion >= 0, posicion + 2 <= min(limite, escalares.count),
              let alto = valorHexadecimal(escalares[posicion]),
              let bajo = valorHexadecimal(escalares[posicion + 1]) else { return nil }
        return alto * 16 + bajo
    }
}

// MARK: - Utilidades

private func esBlanco(_ escalar: Unicode.Scalar) -> Bool {
    escalar == " " || escalar == "\t" || escalar == "\n" || escalar == "\r"
}

private func digito(_ escalar: Unicode.Scalar) -> Int? {
    guard escalar.value >= 48, escalar.value <= 57 else { return nil }
    return Int(escalar.value) - 48
}

private func valorHexadecimal(_ escalar: Unicode.Scalar) -> Int? {
    switch escalar.value {
    case 48...57: return Int(escalar.value) - 48
    case 65...70: return Int(escalar.value) - 55
    case 97...102: return Int(escalar.value) - 87
    default: return nil
    }
}

extension String {
    /// Sin los espacios de relleno de los extremos (solo el espacio ASCII).
    func trimmingSpaces() -> String {
        var vista = Substring(self)
        while vista.first == " " { vista.removeFirst() }
        while vista.last == " " { vista.removeLast() }
        return String(vista)
    }
}
