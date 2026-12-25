/// Tabla de ítems del formato BCBP «M» (IATA BCBP Implementation Guide, versión 7).
/// Tamaños, orden, nivel de riesgo y sección de cada ítem. Los textos van en el catálogo (T6).
public struct BCBPDefinicionCampo: Equatable, Hashable, Sendable {
    public let item: Int
    /// Tamaño fijo en caracteres; `nil` si es variable (ítems 4 y 30).
    public let tamano: Int?
    public let riesgo: BCBPRiesgo
    public let seccion: BCBPSeccion

    public init(item: Int, tamano: Int?, riesgo: BCBPRiesgo, seccion: BCBPSeccion) {
        self.item = item
        self.tamano = tamano
        self.riesgo = riesgo
        self.seccion = seccion
    }
}

public enum BCBPCampos {
    /// Longitud mínima de una tarjeta: cabecera (23) más los obligatorios de un tramo (37).
    public static let longitudMinima = 60
    public static let longitudCabecera = 23
    public static let longitudObligatoriosTramo = 37

    /// Cabecera, una sola vez.
    public static let cabecera: [BCBPDefinicionCampo] = [
        .init(item: 1, tamano: 1, riesgo: .tecnico, seccion: .tecnicos),
        .init(item: 5, tamano: 1, riesgo: .tecnico, seccion: .tecnicos),
        .init(item: 11, tamano: 20, riesgo: .alto, seccion: .identidad),
        .init(item: 253, tamano: 1, riesgo: .tecnico, seccion: .reserva)
    ]

    /// Obligatorios de cada tramo, sin el ítem 6 (tamaño del bloque variable), que va justo después.
    public static let obligatorios: [BCBPDefinicionCampo] = [
        .init(item: 7, tamano: 7, riesgo: .alto, seccion: .reserva),
        .init(item: 26, tamano: 3, riesgo: .medio, seccion: .itinerario),
        .init(item: 38, tamano: 3, riesgo: .medio, seccion: .itinerario),
        .init(item: 42, tamano: 3, riesgo: .medio, seccion: .itinerario),
        .init(item: 43, tamano: 5, riesgo: .medio, seccion: .itinerario),
        .init(item: 46, tamano: 3, riesgo: .medio, seccion: .itinerario),
        .init(item: 71, tamano: 1, riesgo: .bajo, seccion: .itinerario),
        .init(item: 104, tamano: 4, riesgo: .bajo, seccion: .itinerario),
        .init(item: 107, tamano: 5, riesgo: .bajo, seccion: .itinerario),
        .init(item: 113, tamano: 1, riesgo: .bajo, seccion: .itinerario)
    ]

    public static let tamanoBloqueVariable = BCBPDefinicionCampo(item: 6, tamano: 2, riesgo: .tecnico, seccion: .tecnicos)
    public static let inicioVersion = BCBPDefinicionCampo(item: 8, tamano: 1, riesgo: .tecnico, seccion: .tecnicos)
    public static let numeroVersion = BCBPDefinicionCampo(item: 9, tamano: 1, riesgo: .tecnico, seccion: .tecnicos)
    public static let tamanoBloqueUnico = BCBPDefinicionCampo(item: 10, tamano: 2, riesgo: .tecnico, seccion: .tecnicos)

    /// Condicionales únicos, dentro del bloque del ítem 10. El plan no clasifica los ítems 15, 22 y 21:
    /// aquí van como riesgo bajo (descripción del pasajero, fecha de emisión, aerolínea emisora).
    public static let unicos: [BCBPDefinicionCampo] = [
        .init(item: 15, tamano: 1, riesgo: .bajo, seccion: .identidad),
        .init(item: 12, tamano: 1, riesgo: .tecnico, seccion: .tecnicos),
        .init(item: 14, tamano: 1, riesgo: .tecnico, seccion: .tecnicos),
        .init(item: 22, tamano: 4, riesgo: .bajo, seccion: .reserva),
        .init(item: 16, tamano: 1, riesgo: .tecnico, seccion: .tecnicos),
        .init(item: 21, tamano: 3, riesgo: .bajo, seccion: .reserva),
        .init(item: 23, tamano: 13, riesgo: .medio, seccion: .equipaje),
        .init(item: 31, tamano: 13, riesgo: .medio, seccion: .equipaje),
        .init(item: 32, tamano: 13, riesgo: .medio, seccion: .equipaje)
    ]

    public static let tamanoBloqueRepetido = BCBPDefinicionCampo(item: 17, tamano: 2, riesgo: .tecnico, seccion: .tecnicos)

    /// Condicionales repetidos, dentro del bloque del ítem 17 de cada tramo.
    public static let repetidos: [BCBPDefinicionCampo] = [
        .init(item: 142, tamano: 3, riesgo: .alto, seccion: .reserva),
        .init(item: 143, tamano: 10, riesgo: .alto, seccion: .reserva),
        .init(item: 18, tamano: 1, riesgo: .medio, seccion: .identidad),
        .init(item: 108, tamano: 1, riesgo: .medio, seccion: .reserva),
        .init(item: 19, tamano: 3, riesgo: .medio, seccion: .itinerario),
        .init(item: 20, tamano: 3, riesgo: .alto, seccion: .identidad),
        .init(item: 236, tamano: 16, riesgo: .alto, seccion: .identidad),
        .init(item: 89, tamano: 1, riesgo: .bajo, seccion: .reserva),
        .init(item: 118, tamano: 3, riesgo: .bajo, seccion: .equipaje),
        .init(item: 254, tamano: 1, riesgo: .bajo, seccion: .itinerario)
    ]

    /// Uso propio de la aerolínea: el resto del bloque del ítem 6.
    public static let usoAerolinea = BCBPDefinicionCampo(item: 4, tamano: nil, riesgo: .opaco, seccion: .tecnicos)

    public static let inicioSeguridad = BCBPDefinicionCampo(item: 25, tamano: 1, riesgo: .tecnico, seccion: .seguridad)
    public static let tipoSeguridad = BCBPDefinicionCampo(item: 28, tamano: 1, riesgo: .tecnico, seccion: .seguridad)
    public static let longitudSeguridad = BCBPDefinicionCampo(item: 29, tamano: 2, riesgo: .tecnico, seccion: .seguridad)
    public static let datosSeguridad = BCBPDefinicionCampo(item: 30, tamano: nil, riesgo: .opaco, seccion: .seguridad)

    /// Datos dentro de un bloque que este decodificador no sabe interpretar (los añadiría una versión
    /// posterior del formato). No es un ítem de IATA: lleva el número 0 y se trata como opaco.
    public static let desconocido = BCBPDefinicionCampo(item: 0, tamano: nil, riesgo: .opaco, seccion: .tecnicos)

    /// Todos los ítems conocidos, en el orden en que pueden aparecer.
    public static let todos: [BCBPDefinicionCampo] =
        cabecera + obligatorios
        + [tamanoBloqueVariable, inicioVersion, numeroVersion, tamanoBloqueUnico] + unicos
        + [tamanoBloqueRepetido] + repetidos
        + [usoAerolinea, inicioSeguridad, tipoSeguridad, longitudSeguridad, datosSeguridad]

    public static func definicion(item: Int) -> BCBPDefinicionCampo? {
        if item == 0 { return desconocido }
        return todos.first { $0.item == item }
    }
}
