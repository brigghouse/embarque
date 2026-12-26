import Foundation

/// Resultado de decodificar una tarjeta de embarque en formato IATA BCBP «M».
///
/// Las posiciones (`BCBPCampo.rango`) se cuentan en escalares Unicode de `textoBruto`; en un
/// código bien formado (solo ASCII) coinciden con los caracteres.
public struct BCBPDocumento: Equatable, Hashable, Sendable {
    /// El texto leído, sin los saltos de línea finales.
    public var textoBruto: String
    /// Ítem 11 completo, sin el relleno (`APELLIDO/NOMBRE`).
    public var nombre: String
    public var apellido: String?
    public var nombrePila: String?
    /// Ítem 253.
    public var billeteElectronico: Character
    /// Ítem 9, si es un dígito.
    public var version: Int?
    /// De 1 a 4.
    public var tramos: [BCBPTramo]
    public var seguridad: BCBPSeguridad?
    /// Todos los campos, en orden de aparición.
    public var campos: [BCBPCampo]
    public var avisos: [BCBPAviso]

    public init(
        textoBruto: String, nombre: String, apellido: String? = nil, nombrePila: String? = nil,
        billeteElectronico: Character = "E", version: Int? = nil, tramos: [BCBPTramo],
        seguridad: BCBPSeguridad? = nil, campos: [BCBPCampo] = [], avisos: [BCBPAviso] = []
    ) {
        self.textoBruto = textoBruto
        self.nombre = nombre
        self.apellido = apellido
        self.nombrePila = nombrePila
        self.billeteElectronico = billeteElectronico
        self.version = version
        self.tramos = tramos
        self.seguridad = seguridad
        self.campos = campos
        self.avisos = avisos
    }

    /// Primer campo con ese número de ítem; `tramo` (1...4) para los repetidos, `nil` para los únicos.
    public func campo(_ item: Int, tramo: Int? = nil) -> BCBPCampo? {
        campos.first { $0.item == item && $0.tramo == tramo }
    }
}

public struct BCBPTramo: Equatable, Hashable, Sendable {
    /// Número de tramo, de 1 a 4.
    public var indice: Int
    public var localizador: String
    public var origen: String
    public var destino: String
    public var operadora: String
    public var vuelo: String
    /// Ítem 46 si es un número entre 1 y 366.
    public var diaJuliano: Int?
    /// Mediodía UTC del día de vuelo. Solo la rellena `decodificar(_:referencia:)` o `BCBPFechas.completar`.
    public var fechaDeducida: Date?
    /// `true` si el año sale de la cercanía a la fecha de referencia; `false` si lo fija la fecha de emisión (ítem 22).
    public var anioDeducido: Bool
    public var cabina: Character
    public var asiento: String?
    public var secuencia: String?
    public var estado: Character
    public var comercializadora: String?
    public var aerolineaViajeroFrecuente: String?
    public var viajeroFrecuente: String?
    public var codigoNumericoAerolinea: String?
    public var numeroDocumento: String?
    public var franquicia: String?
    public var viaRapida: Character?
    public var usoAerolinea: String?

    public init(
        indice: Int, localizador: String, origen: String, destino: String, operadora: String,
        vuelo: String, diaJuliano: Int? = nil, fechaDeducida: Date? = nil, anioDeducido: Bool = false,
        cabina: Character = " ", asiento: String? = nil, secuencia: String? = nil,
        estado: Character = " ", comercializadora: String? = nil,
        aerolineaViajeroFrecuente: String? = nil, viajeroFrecuente: String? = nil,
        codigoNumericoAerolinea: String? = nil, numeroDocumento: String? = nil,
        franquicia: String? = nil, viaRapida: Character? = nil, usoAerolinea: String? = nil
    ) {
        self.indice = indice
        self.localizador = localizador
        self.origen = origen
        self.destino = destino
        self.operadora = operadora
        self.vuelo = vuelo
        self.diaJuliano = diaJuliano
        self.fechaDeducida = fechaDeducida
        self.anioDeducido = anioDeducido
        self.cabina = cabina
        self.asiento = asiento
        self.secuencia = secuencia
        self.estado = estado
        self.comercializadora = comercializadora
        self.aerolineaViajeroFrecuente = aerolineaViajeroFrecuente
        self.viajeroFrecuente = viajeroFrecuente
        self.codigoNumericoAerolinea = codigoNumericoAerolinea
        self.numeroDocumento = numeroDocumento
        self.franquicia = franquicia
        self.viaRapida = viaRapida
        self.usoAerolinea = usoAerolinea
    }

    /// Número de billete completo (ítems 142 + 143), si están los dos.
    public var billete: String? {
        guard let numero = numeroDocumento else { return nil }
        return (codigoNumericoAerolinea ?? "") + numero
    }
}

public struct BCBPSeguridad: Equatable, Hashable, Sendable {
    /// Ítem 28.
    public var tipo: Character?
    /// Ítem 29, si es hexadecimal.
    public var longitudDeclarada: Int?
    /// Ítem 30: lo que haya, aunque sea menos de lo declarado.
    public var datos: String

    public init(tipo: Character? = nil, longitudDeclarada: Int? = nil, datos: String = "") {
        self.tipo = tipo
        self.longitudDeclarada = longitudDeclarada
        self.datos = datos
    }
}

public struct BCBPCampo: Equatable, Hashable, Sendable, Identifiable {
    public enum Estado: String, Sendable, CaseIterable {
        case completo
        /// Solo espacios: la aerolínea no rellenó el dato.
        case vacio
        /// El bloque se acabó antes de que el campo cupiera entero.
        case parcial
    }

    /// Número de ítem IATA. `0` = datos que este decodificador no conoce (versión más nueva).
    public var item: Int
    /// Tramo (1...4) si el campo se repite por tramo; `nil` si es único.
    public var tramo: Int?
    /// Posición en `textoBruto`, para resaltarla.
    public var rango: Range<Int>
    public var valorBruto: String
    /// Sin espacios de relleno.
    public var valorLimpio: String
    public var estado: Estado
    public var riesgo: BCBPRiesgo
    public var seccion: BCBPSeccion

    public init(
        item: Int, tramo: Int? = nil, rango: Range<Int>, valorBruto: String, valorLimpio: String,
        estado: Estado, riesgo: BCBPRiesgo, seccion: BCBPSeccion
    ) {
        self.item = item
        self.tramo = tramo
        self.rango = rango
        self.valorBruto = valorBruto
        self.valorLimpio = valorLimpio
        self.estado = estado
        self.riesgo = riesgo
        self.seccion = seccion
    }

    public var id: String { "\(item)@\(rango.lowerBound)" }
}

public enum BCBPRiesgo: String, Sendable, CaseIterable {
    case alto, medio, bajo, tecnico, opaco
}

public enum BCBPSeccion: String, Sendable, CaseIterable {
    case identidad, reserva, itinerario, equipaje, tecnicos, seguridad
}

/// Cosas raras que no impiden decodificar.
public enum BCBPAviso: Equatable, Hashable, Sendable {
    case caracteresNoASCII(posiciones: [Int])
    /// Hay minúsculas en la cabecera o en los obligatorios del primer tramo.
    case minusculas
    /// El bloque se acabó a mitad de un campo.
    case campoParcial(item: Int, tramo: Int?)
    /// El tamaño de un bloque interior (ítems 10 o 17) no es hexadecimal o no cabe en el bloque del ítem 6.
    case tamanoIncoherente(item: Int, posicion: Int)
    /// El bloque variable del primer tramo no empieza por `>`; se entrega entero como uso de la aerolínea.
    case sinMarcaDeVersion(posicion: Int)
    /// Sobran caracteres dentro de un bloque después del último campo conocido (¿versión más nueva?).
    case datosDesconocidos(rango: Range<Int>)
    case diaJulianoInvalido(tramo: Int)
    /// El bloque de seguridad declara más datos de los que hay, o su longitud no es hexadecimal.
    case seguridadIncompleta(declarado: Int?, real: Int)
    /// Hay texto después del final de la tarjeta.
    case datosSobrantes(rango: Range<Int>)
}

public enum BCBPError: Error, Equatable, Hashable, Sendable {
    case vacio
    case demasiadoCorto(Int)
    case formatoNoM(Character)
    case tramosInvalidos
    case tamanoNoHexadecimal(posicion: Int)
    case tamanoExcedeTexto(posicion: Int)
    /// Mucho más texto del que cabe en una tarjeta: no se intenta leer.
    case demasiadoLargo
}
