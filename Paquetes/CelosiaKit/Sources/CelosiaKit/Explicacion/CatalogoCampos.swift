/// Lo que se le cuenta al usuario de un campo del código.
public struct FichaCampo: Equatable, Sendable, Identifiable {
    /// Número de ítem IATA (0 = datos desconocidos).
    public let item: Int
    public let riesgo: BCBPRiesgo
    public let seccion: BCBPSeccion
    public let nombre: TextoBilingue
    /// Qué es el dato.
    public let explicacion: TextoBilingue
    /// Qué puede hacer alguien con él.
    public let queHacen: TextoBilingue
    public let consejo: TextoBilingue

    public var id: Int { item }
}

/// Nombre, explicación, riesgo y consejo de cada ítem del formato BCBP, en español e inglés.
///
/// Los textos no acusan a ninguna aerolínea ni afirman que una web concreta sea vulnerable hoy.
public enum CatalogoCampos {
    public static func ficha(item: Int) -> FichaCampo? {
        indice[item]
    }

    public static func ficha(de campo: BCBPCampo) -> FichaCampo? {
        indice[campo.item]
    }

    /// Todas las fichas, en el orden en que los ítems aparecen en el código.
    public static let fichas: [FichaCampo] = definiciones.map { definicion in
        let riesgo = BCBPCampos.definicion(item: definicion.item)?.riesgo ?? .opaco
        let seccion = BCBPCampos.definicion(item: definicion.item)?.seccion ?? .tecnicos
        return FichaCampo(
            item: definicion.item, riesgo: riesgo, seccion: seccion,
            nombre: definicion.nombre, explicacion: definicion.explicacion,
            queHacen: definicion.queHacen ?? queHacenPorDefecto(riesgo),
            consejo: definicion.consejo ?? consejoPorDefecto(riesgo)
        )
    }

    private static let indice: [Int: FichaCampo] = Dictionary(uniqueKeysWithValues: fichas.map { ($0.item, $0) })

    // MARK: Riesgo y secciones

    public static func nombre(_ riesgo: BCBPRiesgo) -> TextoBilingue {
        switch riesgo {
        case .alto: T("Riesgo alto", "High risk")
        case .medio: T("Riesgo medio", "Medium risk")
        case .bajo: T("Riesgo bajo", "Low risk")
        case .tecnico: T("Dato técnico", "Technical data")
        case .opaco: T("Contenido desconocido", "Unknown content")
        }
    }

    /// Mensaje base de cada nivel (PLAN, clasificación de riesgo).
    public static func mensaje(_ riesgo: BCBPRiesgo) -> TextoBilingue {
        switch riesgo {
        case .alto:
            T("Con el localizador y el apellido se puede abrir la reserva en la web de muchas aerolíneas.",
              "With the booking reference and the surname, a booking can be opened on many airline websites.")
        case .medio:
            T("Dicen dónde estás y cuándo no estás en casa.",
              "They tell where you are and when you are away from home.")
        case .bajo:
            T("Poco útiles por sí solos.", "Of little use on their own.")
        case .tecnico:
            T("Estructura del código: no dice nada de ti.", "Structure of the code: it says nothing about you.")
        case .opaco:
            T("No sabemos qué contiene; trátalo como sensible.", "We don't know what it contains; treat it as sensitive.")
        }
    }

    public static func nombre(_ seccion: BCBPSeccion) -> TextoBilingue {
        switch seccion {
        case .identidad: T("Identidad", "Identity")
        case .reserva: T("Reserva", "Booking")
        case .itinerario: T("Itinerario", "Itinerary")
        case .equipaje: T("Equipaje", "Baggage")
        case .tecnicos: T("Técnicos", "Technical")
        case .seguridad: T("Seguridad", "Security")
        }
    }

    public static func nombre(_ estado: BCBPCampo.Estado) -> TextoBilingue {
        switch estado {
        case .completo: T("Completo", "Complete")
        case .vacio: T("Tu aerolínea no rellenó este dato.", "Your airline left this field empty.")
        case .parcial: T("El código se corta a mitad de este dato.", "The code ends halfway through this field.")
        }
    }

    private static func queHacenPorDefecto(_ riesgo: BCBPRiesgo) -> TextoBilingue {
        switch riesgo {
        case .alto, .medio:
            T("Combinado con otros datos de la tarjeta ayuda a identificarte o a localizarte.",
              "Combined with other data on the pass, it helps to identify or locate you.")
        case .bajo:
            T("Por sí solo, casi nada. Junto con el vuelo y la fecha ayuda a confirmar que la tarjeta es tuya.",
              "On its own, almost nothing. Together with the flight and date it helps confirm the pass is yours.")
        case .tecnico:
            T("Nada: describe cómo está construido el código, no a ti ni a tu viaje.",
              "Nothing: it describes how the code is built, not you or your trip.")
        case .opaco:
            T("No lo sabemos. Su formato es privado y puede contener datos tuyos.",
              "We don't know. Its format is private and it may contain data about you.")
        }
    }

    private static func consejoPorDefecto(_ riesgo: BCBPRiesgo) -> TextoBilingue {
        switch riesgo {
        case .alto, .medio:
            T("Tápalo antes de compartir la tarjeta.", "Cover it before sharing the pass.")
        case .bajo:
            T("Puedes dejarlo a la vista si lo demás está tapado.", "You can leave it visible if the rest is covered.")
        case .tecnico:
            T("No hace falta tapar el texto, pero el código entero sí: este dato viaja dentro de él.",
              "No need to cover the printed text, but do cover the whole code: this value travels inside it.")
        case .opaco:
            T("Tapa siempre el código entero: es la única forma de no publicar lo que no se puede leer a simple vista.",
              "Always cover the whole code: it is the only way not to publish what cannot be read at a glance.")
        }
    }

    // MARK: Tabla

    private struct Definicion {
        let item: Int
        let nombre: TextoBilingue
        let explicacion: TextoBilingue
        var queHacen: TextoBilingue?
        var consejo: TextoBilingue?
    }

    private static func T(_ es: String, _ en: String) -> TextoBilingue { TextoBilingue(es: es, en: en) }

    private static func D(
        _ item: Int, _ nombre: TextoBilingue, _ explicacion: TextoBilingue,
        queHacen: TextoBilingue? = nil, consejo: TextoBilingue? = nil
    ) -> Definicion {
        Definicion(item: item, nombre: nombre, explicacion: explicacion, queHacen: queHacen, consejo: consejo)
    }

    private static let abrirReserva = T(
        "Junto con el apellido es lo que piden muchas webs de aerolíneas para abrir «Gestionar mi reserva»: desde ahí se pueden ver datos personales y, a veces, cambiar o cancelar el vuelo.",
        "Together with the surname, it is what many airline websites ask for to open “Manage my booking”: from there personal details can be seen and, sometimes, the flight changed or cancelled."
    )

    private static let dondeEstas = T(
        "Sabe dónde vas a estar y cuándo, y por tanto cuándo no estás en casa.",
        "They learn where you will be and when, and so when you are away from home."
    )

    private static let definiciones: [Definicion] = [
        // Cabecera
        D(1, T("Código de formato", "Format code"),
          T("Siempre «M»: indica que el código sigue el formato estándar IATA BCBP para tarjetas de embarque.",
            "Always “M”: it marks the code as following the standard IATA BCBP format for boarding passes.")),
        D(5, T("Número de tramos", "Number of legs"),
          T("Cuántos vuelos van codificados en esta tarjeta, de 1 a 4.",
            "How many flights are encoded in this pass, from 1 to 4."),
          queHacen: T("Sabe si haces escala: si hay más de un tramo, el código lleva también los datos de los otros vuelos.",
                      "They learn whether you have a connection: with more than one leg, the code also carries the other flights.")),
        D(11, T("Nombre del pasajero", "Passenger name"),
          T("Tu apellido y tu nombre tal como figuran en la reserva, separados por una barra.",
            "Your surname and given name as they appear in the booking, separated by a slash."),
          queHacen: T("El apellido es la mitad de la llave: con él y el localizador se abre la reserva en la web de muchas aerolíneas. Además te identifica ante cualquiera que vea la foto.",
                      "The surname is half of the key: with it and the booking reference, a booking can be opened on many airline websites. It also identifies you to anyone who sees the photo."),
          consejo: T("Tapa el nombre impreso y el código entero.", "Cover the printed name and the whole code.")),
        D(253, T("Indicador de billete electrónico", "Electronic ticket indicator"),
          T("Una «E» indica que el billete es electrónico, lo habitual hoy.",
            "An “E” means the ticket is electronic, which is the norm today.")),

        // Obligatorios de cada tramo
        D(7, T("Localizador de la reserva", "Booking reference"),
          T("El código de la reserva (PNR), normalmente seis letras y números. Es la referencia con la que la aerolínea encuentra tu viaje.",
            "The booking code (PNR), usually six letters and digits. It is the reference the airline uses to find your trip."),
          queHacen: abrirReserva,
          consejo: T("Es el dato más importante: tápalo siempre, impreso y dentro del código. Trátalo como una contraseña mientras dure el viaje.",
                     "This is the most important value: always cover it, both printed and inside the code. Treat it like a password for as long as the trip lasts.")),
        D(26, T("Aeropuerto de origen", "Departure airport"),
          T("Código de tres letras del aeropuerto del que sale este vuelo.",
            "Three-letter code of the airport this flight departs from."),
          queHacen: dondeEstas,
          consejo: T("Si quieres enseñar la ruta, déjalo; si no quieres decir dónde estás, tápalo.",
                     "Leave it if you want to show the route; cover it if you'd rather not say where you are.")),
        D(38, T("Aeropuerto de destino", "Arrival airport"),
          T("Código de tres letras del aeropuerto al que llega este vuelo.",
            "Three-letter code of the airport this flight arrives at."),
          queHacen: dondeEstas,
          consejo: T("Si quieres enseñar la ruta, déjalo; si no quieres decir adónde vas, tápalo.",
                     "Leave it if you want to show the route; cover it if you'd rather not say where you are going.")),
        D(42, T("Aerolínea operadora", "Operating carrier"),
          T("Código de dos o tres caracteres de la compañía que opera el vuelo.",
            "Two- or three-character code of the airline operating the flight."),
          queHacen: T("Dice qué compañía gestiona tu viaje, y por tanto a cuál tendría que dirigirse quien tenga los demás datos.",
                      "It tells which airline handles your trip, and so which one someone holding the other details would turn to."),
          consejo: T("Por sí sola importa poco; lo que hay que tapar es el localizador.",
                     "It matters little on its own; what must be covered is the booking reference.")),
        D(43, T("Número de vuelo", "Flight number"),
          T("El número del vuelo, con ceros a la izquierda y a veces una letra final.",
            "The flight number, zero-padded and sometimes followed by a letter."),
          queHacen: T("Con el número de vuelo y la fecha cualquiera puede seguir el avión en tiempo real y saber a qué hora aterrizas.",
                      "With the flight number and date anyone can track the plane in real time and know when you land."),
          consejo: T("Tápalo si no quieres que se sepa en qué avión vas.", "Cover it if you don't want people to know which plane you are on.")),
        D(46, T("Fecha de vuelo", "Flight date"),
          T("El día del año en que sale el vuelo (del 1 al 366). El código no guarda el año: Celosía lo deduce.",
            "The day of the year the flight departs (1 to 366). The code does not store the year: Celosía works it out."),
          queHacen: dondeEstas,
          consejo: T("Si publicas la foto antes de volar, piensa que estás anunciando tu ausencia.",
                     "If you post the photo before flying, bear in mind you are announcing your absence.")),
        D(71, T("Cabina", "Cabin"),
          T("Una letra que indica la cabina o la clase en la que viajas. Cada aerolínea usa sus propias letras.",
            "A letter for the cabin or class you travel in. Each airline uses its own letters.")),
        D(104, T("Asiento", "Seat"),
          T("Fila y letra de tu asiento. Puede venir vacío, o «INF» para un bebé sin asiento.",
            "Row and letter of your seat. It can be empty, or “INF” for an infant without a seat."),
          queHacen: T("Quien vaya en el mismo vuelo sabría dónde te sientas. Fuera del avión no sirve de mucho.",
                      "Someone on the same flight would know where you sit. Outside the plane it is of little use.")),
        D(107, T("Secuencia de facturación", "Check-in sequence number"),
          T("El orden en que facturaste en este vuelo: 27 significa que fuiste la persona número 27.",
            "The order in which you checked in for this flight: 27 means you were the 27th person."),
          queHacen: T("Algunas aerolíneas lo usan, junto con otros datos, para identificar la tarjeta en sus sistemas.",
                      "Some airlines use it, along with other data, to identify the pass in their systems."),
          consejo: T("Celosía lo tapa por precaución cuando lo encuentra impreso.", "Celosía covers it as a precaution when it finds it printed.")),
        D(113, T("Estado del pasajero", "Passenger status"),
          T("Un carácter que indica en qué punto está tu facturación (por ejemplo, si ya tienes asiento o estás en lista de espera).",
            "One character telling how far your check-in has got (for instance, whether you already have a seat or are on standby).")),
        D(6, T("Tamaño del bloque variable", "Size of the variable block"),
          T("Cuántos caracteres de datos opcionales siguen en este tramo, escrito en hexadecimal.",
            "How many characters of optional data follow in this leg, written in hexadecimal.")),

        // Condicionales únicos
        D(8, T("Marca de versión", "Version marker"),
          T("El signo «>» que abre los datos opcionales y anuncia el número de versión.",
            "The “>” sign that opens the optional data and announces the version number.")),
        D(9, T("Versión del formato", "Format version"),
          T("La edición del estándar con la que se generó el código. Celosía se guía por los tamaños de cada bloque, así que suele poder leer también las que no conoce.",
            "The edition of the standard the code was generated with. Celosía goes by the size of each block, so it can usually read editions it does not know too.")),
        D(10, T("Tamaño del bloque único", "Size of the unique block"),
          T("Cuántos caracteres ocupan los datos opcionales que aparecen una sola vez en la tarjeta.",
            "How many characters the optional data that appears once per pass takes up.")),
        D(15, T("Descripción del pasajero", "Passenger description"),
          T("Un código que clasifica al pasajero: adulto, niño, bebé y otras categorías.",
            "A code classifying the passenger: adult, child, infant and other categories."),
          queHacen: T("Sabe si quien viaja es un menor o un adulto.", "They learn whether the traveller is a minor or an adult.")),
        D(12, T("Origen de la facturación", "Source of check-in"),
          T("Dónde facturaste: web, mostrador, quiosco, móvil…", "Where you checked in: web, desk, kiosk, mobile…")),
        D(14, T("Origen de la tarjeta", "Source of boarding pass issuance"),
          T("Dónde se emitió la tarjeta: web, mostrador, quiosco, móvil…", "Where the pass was issued: web, desk, kiosk, mobile…")),
        D(22, T("Fecha de emisión", "Date of issue"),
          T("Cuándo se emitió la tarjeta: último dígito del año y día del año.",
            "When the pass was issued: last digit of the year and day of the year."),
          queHacen: T("Sabe cuándo facturaste, y con ello acota el año del vuelo.", "They learn when you checked in, which narrows down the year of the flight.")),
        D(16, T("Tipo de documento", "Document type"),
          T("«B» si es una tarjeta de embarque, «I» si es un recibo de itinerario.",
            "“B” for a boarding pass, “I” for an itinerary receipt.")),
        D(21, T("Aerolínea emisora", "Issuing airline"),
          T("Código de la compañía que emitió la tarjeta, que puede no ser la que opera el vuelo.",
            "Code of the airline that issued the pass, which may differ from the one operating the flight."),
          queHacen: T("Indica con qué compañía hiciste la gestión.", "It tells which airline you dealt with.")),
        D(23, T("Etiqueta de equipaje", "Baggage tag"),
          T("El número de la etiqueta de tu maleta facturada y cuántas maletas consecutivas hay.",
            "The number on your checked bag's tag and how many consecutive bags there are."),
          queHacen: T("Con el número de etiqueta se puede seguir la maleta en los servicios de rastreo de equipaje, y sirve de prueba para reclamarla.",
                      "With the tag number a bag can be followed on baggage tracing services, and it works as proof when claiming it."),
          consejo: T("Tapa también el resguardo adhesivo del equipaje si sale en la foto.", "Also cover the adhesive baggage receipt if it shows in the photo.")),
        D(31, T("Segunda etiqueta de equipaje", "Second baggage tag"),
          T("Otra etiqueta de equipaje, cuando los números no son consecutivos.",
            "Another baggage tag, when the numbers are not consecutive."),
          queHacen: T("Lo mismo que la primera etiqueta: seguir o reclamar esa maleta.", "The same as the first tag: tracing or claiming that bag.")),
        D(32, T("Tercera etiqueta de equipaje", "Third baggage tag"),
          T("Una tercera etiqueta de equipaje no consecutiva.", "A third, non-consecutive baggage tag."),
          queHacen: T("Lo mismo que la primera etiqueta: seguir o reclamar esa maleta.", "The same as the first tag: tracing or claiming that bag.")),

        // Condicionales repetidos
        D(17, T("Tamaño del bloque repetido", "Size of the repeated block"),
          T("Cuántos caracteres ocupan los datos opcionales de este tramo.",
            "How many characters this leg's optional data takes up.")),
        D(142, T("Código numérico de la aerolínea", "Airline numeric code"),
          T("Los tres primeros dígitos del número de billete: identifican a la compañía que lo emitió.",
            "The first three digits of the ticket number: they identify the airline that issued it."),
          queHacen: T("Completa el número de billete, que algunas webs aceptan en lugar del localizador.",
                      "It completes the ticket number, which some websites accept in place of the booking reference."),
          consejo: T("Tapa el número de billete entero.", "Cover the whole ticket number.")),
        D(143, T("Número de billete", "Ticket number"),
          T("Los diez dígitos que, con el código de la aerolínea, forman tu número de billete electrónico.",
            "The ten digits that, with the airline code, make up your electronic ticket number."),
          queHacen: T("Muchas aerolíneas admiten el número de billete, junto con el apellido, para consultar o gestionar la reserva.",
                      "Many airlines accept the ticket number, together with the surname, to look up or manage the booking."),
          consejo: T("Tápalo igual que el localizador.", "Cover it just like the booking reference.")),
        D(18, T("Indicador de control adicional", "Selectee indicator"),
          T("Marca que usan algunos países para indicar si el pasajero pasa un control de seguridad adicional.",
            "A flag some countries use to indicate whether the passenger gets additional security screening."),
          queHacen: T("Revela cómo te ha clasificado un sistema de seguridad.", "It reveals how a security system has classified you.")),
        D(108, T("Verificación de documentos", "International document verification"),
          T("Indica si la aerolínea ya comprobó tu pasaporte o visado para este vuelo.",
            "Tells whether the airline has already checked your passport or visa for this flight."),
          queHacen: T("Sabe si viajas con documentación internacional ya revisada.", "They learn whether you travel with international documents already checked.")),
        D(19, T("Aerolínea comercializadora", "Marketing carrier"),
          T("La compañía que te vendió el vuelo, que puede no ser la que lo opera (código compartido).",
            "The airline that sold you the flight, which may not be the one operating it (codeshare)."),
          queHacen: T("Dice qué otra compañía conoce tu reserva.", "It tells which other airline knows about your booking.")),
        D(20, T("Programa de viajero frecuente", "Frequent flyer airline"),
          T("La compañía de tu programa de puntos.", "The airline of your loyalty programme."),
          queHacen: T("Dice en qué programa tienes cuenta: la mitad de lo que hace falta para intentar entrar en ella.",
                      "It tells which programme you hold an account with: half of what is needed to try to get into it."),
          consejo: T("Tápalo junto con el número de viajero frecuente.", "Cover it together with the frequent flyer number.")),
        D(236, T("Número de viajero frecuente", "Frequent flyer number"),
          T("Tu número de socio en el programa de puntos. En el código va completo aunque en el papel salga con asteriscos.",
            "Your membership number in the loyalty programme. The code carries it in full even if the paper shows it with asterisks."),
          queHacen: T("Es el usuario de tu cuenta de puntos. Con él se puede intentar acceder a ella, suplantarte ante atención al cliente o gastar tus puntos.",
                      "It is the user name of your points account. With it someone can try to access it, impersonate you with customer service or spend your points."),
          consejo: T("Tápalo siempre, y tapa el código aunque el número impreso esté enmascarado.",
                     "Always cover it, and cover the code even if the printed number is masked.")),
        D(89, T("Indicador ID/AD", "ID/AD indicator"),
          T("Señala billetes con descuento de empleado del sector o de agencia.",
            "Marks industry-employee or agency discount tickets."),
          queHacen: T("Puede revelar que trabajas en una aerolínea o agencia.", "It can reveal that you work for an airline or agency.")),
        D(118, T("Franquicia de equipaje", "Free baggage allowance"),
          T("Cuánto equipaje incluye tu billete, en piezas o en kilos.", "How much baggage your ticket includes, in pieces or kilos.")),
        D(254, T("Vía rápida", "Fast track"),
          T("Indica si tienes acceso al control de seguridad rápido.", "Tells whether you have access to fast-track security.")),
        D(4, T("Uso propio de la aerolínea", "Airline individual use"),
          T("Un espacio que cada aerolínea rellena como quiere. Su formato es privado: Celosía lo muestra en bruto y no lo interpreta.",
            "A space each airline fills in as it likes. Its format is private: Celosía shows it raw and does not interpret it."),
          queHacen: T("No lo sabemos. Hay aerolíneas que guardan aquí números de cliente, de documento o referencias internas.",
                      "We don't know. Some airlines store customer numbers, document numbers or internal references here.")),

        // Seguridad
        D(25, T("Inicio de datos de seguridad", "Beginning of security data"),
          T("El signo «^» que abre el bloque de seguridad.", "The “^” sign that opens the security block.")),
        D(28, T("Tipo de datos de seguridad", "Type of security data"),
          T("Qué clase de firma o comprobación lleva el código.", "What kind of signature or check the code carries.")),
        D(29, T("Longitud de los datos de seguridad", "Length of security data"),
          T("Cuántos caracteres ocupa la firma, en hexadecimal.", "How many characters the signature takes up, in hexadecimal.")),
        D(30, T("Datos de seguridad", "Security data"),
          T("Una firma digital con la que el aeropuerto comprueba que la tarjeta no se ha alterado. Celosía la muestra, pero no la valida.",
            "A digital signature the airport uses to check the pass has not been altered. Celosía shows it but does not validate it."),
          queHacen: T("Quien copie el código entero copia también la firma: tendría una tarjeta que parece auténtica.",
                      "Whoever copies the whole code copies the signature too: they would hold a pass that looks genuine.")),

        // Fuera del estándar conocido
        D(0, T("Datos que no conocemos", "Data we don't recognise"),
          T("El código lleva aquí caracteres que la versión del estándar que conoce Celosía no describe. Probablemente son campos de una versión más nueva.",
            "The code carries characters here that the version of the standard Celosía knows does not describe. They are probably fields from a newer version."))
    ]
}
