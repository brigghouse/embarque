import Foundation

/// Fechas del formato BCBP: el día de vuelo es un día juliano (1...366) **sin año**.
///
/// Regla (PLAN 4.4): sin fecha de emisión, el año es el que deja el vuelo más cerca de la fecha de
/// referencia, dentro de ±183 días. Con fecha de emisión (ítem 22: último dígito del año + día),
/// ese dígito fija el año de la década más cercana a la referencia y el vuelo cae entre 0 y 364
/// días después de la emisión. Todas las fechas son el **mediodía UTC** de ese día, para que
/// cualquier zona horaria las muestre en el mismo día del calendario.
public enum BCBPFechas {
    public static let ventanaDias = 183

    /// Calendario gregoriano en UTC: úsalo (o su zona horaria) al dar formato a `fechaDeducida`.
    public static var calendario: Calendar {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendario
    }

    public static func esBisiesto(_ anio: Int) -> Bool {
        (anio % 4 == 0 && anio % 100 != 0) || anio % 400 == 0
    }

    public static func diasDelAnio(_ anio: Int) -> Int { esBisiesto(anio) ? 366 : 365 }

    /// Mediodía UTC del día `diaJuliano` de `anio`; `nil` si ese año no tiene ese día.
    public static func fecha(anio: Int, diaJuliano: Int) -> Date? {
        guard diaJuliano >= 1, diaJuliano <= diasDelAnio(anio) else { return nil }
        var componentes = DateComponents()
        componentes.year = anio
        componentes.month = 1
        componentes.day = diaJuliano
        componentes.hour = 12
        return calendario.date(from: componentes)
    }

    /// Día juliano (1...366) y año de una fecha, en UTC.
    public static func diaJuliano(de fecha: Date) -> (anio: Int, dia: Int) {
        let calendario = calendario
        let anio = calendario.component(.year, from: fecha)
        let dia = calendario.ordinality(of: .day, in: .year, for: fecha) ?? 1
        return (anio, dia)
    }

    /// Sin fecha de emisión: el año que deja la fecha más cerca de `referencia` (±183 días).
    public static func deducir(diaJuliano: Int, referencia: Date) -> Date? {
        let anioReferencia = calendario.component(.year, from: referencia)
        var mejor: (fecha: Date, distancia: TimeInterval)?
        for anio in (anioReferencia - 1)...(anioReferencia + 1) {
            guard let candidata = fecha(anio: anio, diaJuliano: diaJuliano) else { continue }
            let distancia = abs(candidata.timeIntervalSince(referencia))
            if mejor == nil || distancia < mejor!.distancia {
                mejor = (candidata, distancia)
            }
        }
        // Medio día de margen: las fechas son mediodías y la referencia puede ser cualquier hora.
        guard let mejor, mejor.distancia <= (Double(ventanaDias) + 0.5) * 86_400 else { return nil }
        return mejor.fecha
    }

    /// Año de emisión a partir del último dígito (ítem 22): el más cercano al año de referencia.
    /// En caso de empate gana el pasado.
    public static func anioDeEmision(digito: Int, referencia: Date) -> Int {
        let anioReferencia = calendario.component(.year, from: referencia)
        let resto = ((anioReferencia - digito) % 10 + 10) % 10
        let anterior = anioReferencia - resto
        let posterior = anterior + 10
        return (anioReferencia - anterior) <= (posterior - anioReferencia) ? anterior : posterior
    }

    /// Interpreta el ítem 22 (`6225` = año acabado en 6, día 225).
    public static func emision(_ item22: String, referencia: Date) -> Date? {
        let escalares = Array(item22.unicodeScalars)
        guard escalares.count == 4, escalares.allSatisfy({ $0.value >= 48 && $0.value <= 57 }) else { return nil }
        let digito = Int(escalares[0].value) - 48
        let dia = escalares[1...].reduce(0) { $0 * 10 + Int($1.value) - 48 }
        return fecha(anio: anioDeEmision(digito: digito, referencia: referencia), diaJuliano: dia)
    }

    /// Con fecha de emisión: el primer día `diaJuliano` entre 0 y 364 días después de emitir.
    public static func deducir(diaJuliano: Int, emision: Date) -> Date? {
        let anio = calendario.component(.year, from: emision)
        for candidato in [anio, anio + 1] {
            guard let candidata = fecha(anio: candidato, diaJuliano: diaJuliano) else { continue }
            let dias = (candidata.timeIntervalSince(emision) / 86_400).rounded()
            if dias >= 0, dias <= 364 { return candidata }
        }
        return nil
    }

    /// Rellena `fechaDeducida` y `anioDeducido` de cada tramo.
    public static func completar(_ documento: BCBPDocumento, referencia: Date) -> BCBPDocumento {
        var resultado = documento
        let emision = documento.campo(22).flatMap { campo in
            campo.estado == .completo ? self.emision(campo.valorBruto, referencia: referencia) : nil
        }
        for indice in resultado.tramos.indices {
            guard let dia = resultado.tramos[indice].diaJuliano else {
                resultado.tramos[indice].fechaDeducida = nil
                resultado.tramos[indice].anioDeducido = false
                continue
            }
            if let emision, let fecha = deducir(diaJuliano: dia, emision: emision) {
                resultado.tramos[indice].fechaDeducida = fecha
                resultado.tramos[indice].anioDeducido = false
            } else if let fecha = deducir(diaJuliano: dia, referencia: referencia) {
                resultado.tramos[indice].fechaDeducida = fecha
                resultado.tramos[indice].anioDeducido = true
            } else {
                resultado.tramos[indice].fechaDeducida = nil
                resultado.tramos[indice].anioDeducido = false
            }
        }
        return resultado
    }
}
