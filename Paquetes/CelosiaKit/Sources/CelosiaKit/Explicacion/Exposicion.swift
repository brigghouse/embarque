/// Resumen de lo que expone una tarjeta: alimenta el medidor de exposición y la lista de consejos.
public struct ResumenExposicion: Equatable, Sendable {
    public enum Tipo: String, Sendable, CaseIterable {
        /// Localizador y apellido: la llave de la reserva.
        case reserva
        case billete
        case viajeroFrecuente
        case itinerario
        case equipaje
        case usoAerolinea
        case firma
        /// Campos de una versión del formato que no conocemos.
        case desconocido
    }

    public struct Dato: Equatable, Sendable, Identifiable {
        public let tipo: Tipo
        public let riesgo: BCBPRiesgo
        public let titulo: TextoBilingue
        public let detalle: TextoBilingue
        public let consejo: TextoBilingue
        /// Ítems del código que lo sostienen.
        public let items: [Int]
        public var id: String { tipo.rawValue }
    }

    /// Campos distintos, con valor, de cada nivel (un mismo valor repetido en varios tramos cuenta una vez).
    public let altos: Int
    public let medios: Int
    public let bajos: Int
    public let opacos: Int
    /// De más a menos grave.
    public let datos: [Dato]

    /// El peor nivel presente: `.alto`, `.medio` o `.bajo`.
    public var nivel: BCBPRiesgo {
        if altos > 0 { return .alto }
        if medios > 0 || opacos > 0 { return .medio }
        return .bajo
    }

    public init(_ documento: BCBPDocumento) {
        var vistos = Set<String>()
        var cuenta: [BCBPRiesgo: Int] = [:]
        for campo in documento.campos where campo.estado != .vacio {
            let clave = "\(campo.item)|\(campo.valorLimpio)"
            if vistos.insert(clave).inserted {
                cuenta[campo.riesgo, default: 0] += 1
            }
        }
        altos = cuenta[.alto] ?? 0
        medios = cuenta[.medio] ?? 0
        bajos = cuenta[.bajo] ?? 0
        opacos = cuenta[.opaco] ?? 0

        func hay(_ item: Int) -> Bool {
            documento.campos.contains { $0.item == item && $0.estado != .vacio }
        }
        func T(_ es: String, _ en: String) -> TextoBilingue { TextoBilingue(es: es, en: en) }

        var datos: [Dato] = []
        if hay(7) {
            datos.append(Dato(
                tipo: .reserva, riesgo: .alto,
                titulo: T("Localizador y apellido", "Booking reference and surname"),
                detalle: T("Juntos abren la gestión de la reserva en la web de muchas aerolíneas.",
                           "Together they open booking management on many airline websites."),
                consejo: T("Tapa el localizador, tu nombre y el código entero antes de publicar la foto.",
                           "Cover the booking reference, your name and the whole code before posting the photo."),
                items: [7, 11]))
        }
        if hay(143) {
            datos.append(Dato(
                tipo: .billete, riesgo: .alto,
                titulo: T("Número de billete", "Ticket number"),
                detalle: T("Muchas aerolíneas lo aceptan en lugar del localizador.",
                           "Many airlines accept it in place of the booking reference."),
                consejo: T("Tápalo igual que el localizador.", "Cover it just like the booking reference."),
                items: [142, 143]))
        }
        if hay(236) {
            datos.append(Dato(
                tipo: .viajeroFrecuente, riesgo: .alto,
                titulo: T("Número de viajero frecuente", "Frequent flyer number"),
                detalle: T("El código lo lleva completo aunque en el papel salga enmascarado.",
                           "The code carries it in full even if the paper shows it masked."),
                consejo: T("Tapa el código aunque el número impreso tenga asteriscos.",
                           "Cover the code even if the printed number has asterisks."),
                items: [20, 236]))
        }
        if hay(26) || hay(38) || hay(43) || hay(46) {
            datos.append(Dato(
                tipo: .itinerario, riesgo: .medio,
                titulo: T("Ruta, vuelo y fecha", "Route, flight and date"),
                detalle: T("Dicen dónde estás y cuándo no estás en casa.",
                           "They tell where you are and when you are away from home."),
                consejo: T("Si vas a publicar la foto, mejor a la vuelta que antes de salir.",
                           "If you are going to post the photo, better once you are back than before leaving."),
                items: [26, 38, 42, 43, 46]))
        }
        if hay(23) || hay(31) || hay(32) {
            datos.append(Dato(
                tipo: .equipaje, riesgo: .medio,
                titulo: T("Etiqueta de equipaje", "Baggage tag"),
                detalle: T("Permite seguir tu maleta y sirve de prueba para reclamarla.",
                           "It lets someone trace your bag and works as proof when claiming it."),
                consejo: T("Tapa también el resguardo adhesivo de la maleta si aparece.",
                           "Also cover the adhesive bag receipt if it shows."),
                items: [23, 31, 32]))
        }
        if hay(4) {
            datos.append(Dato(
                tipo: .usoAerolinea, riesgo: .opaco,
                titulo: T("Datos propios de la aerolínea", "Airline's own data"),
                detalle: T("No sabemos qué contienen: su formato es privado.",
                           "We don't know what they contain: their format is private."),
                consejo: T("Solo tapar el código entero los protege.", "Only covering the whole code protects them."),
                items: [4]))
        }
        if hay(30) {
            datos.append(Dato(
                tipo: .firma, riesgo: .opaco,
                titulo: T("Firma digital", "Digital signature"),
                detalle: T("Quien copie el código copia también la firma que lo hace parecer auténtico.",
                           "Whoever copies the code also copies the signature that makes it look genuine."),
                consejo: T("Tapa el código entero, no solo una parte.", "Cover the whole code, not just part of it."),
                items: [30]))
        }
        if hay(0) {
            datos.append(Dato(
                tipo: .desconocido, riesgo: .opaco,
                titulo: T("Campos que no conocemos", "Fields we don't recognise"),
                detalle: T("El código usa una versión del formato más nueva que la que conoce Celosía.",
                           "The code uses a newer version of the format than the one Celosía knows."),
                consejo: T("Trátalos como sensibles: tapa el código entero.", "Treat them as sensitive: cover the whole code."),
                items: [0]))
        }
        self.datos = datos
    }
}
