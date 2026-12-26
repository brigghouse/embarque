#if canImport(Vision) && canImport(CoreGraphics) && canImport(ImageIO)
import CoreGraphics
import Foundation

/// Todo lo que se sabe de una imagen recién abierta.
public struct AnalisisTarjeta: Sendable {
    public let imagen: ImagenTarjeta
    /// Todos los códigos encontrados, sean o no tarjetas.
    public let lecturas: [LecturaCodigo]
    /// La tarjeta decodificada, con fechas deducidas; `nil` si hay `problema`.
    public let documento: BCBPDocumento?
    /// El código del que salió `documento`.
    public let lectura: LecturaCodigo?
    /// Por qué no hay tarjeta. Aun así se pueden tapar zonas a mano («Tapar a mano»).
    public let problema: ProblemaLectura?
    public let textos: [TextoReconocido]
    /// `false` si el reconocimiento de texto no pudo ejecutarse: solo se proponen los códigos.
    public let textoDisponible: Bool
    /// Propuesta de zonas: los códigos y los textos sensibles.
    public let zonas: [ZonaTapada]
    /// Página analizada y total, si venía de un PDF de varias. Las demás páginas no se exportan.
    public var pagina: (numero: Int, total: Int)?
    /// La comprobación del texto no es de fiar: pásalo a `Publicador` y a `Verificador`.
    public var letraPequena: Bool { textos.letraPequena(en: imagen.tamano) }
}

/// Abrir → leer → decodificar → proponer zonas. Sin red y sin escribir en disco.
public enum Analizador {
    /// Síncrono y lento (Vision): llámalo fuera del hilo principal o usa `analizar(datos:)`.
    public static func analizar(_ imagen: ImagenTarjeta, referencia: Date = Date()) -> AnalisisTarjeta {
        let lecturas = LectorCodigos().leerConDetalle(imagen, aFondo: true).lecturas
        var documento: BCBPDocumento?
        var lectura: LecturaCodigo?
        var problema: ProblemaLectura?
        do {
            let tarjeta = try ClasificadorLectura.tarjeta(entre: lecturas.map(\.carga), referencia: referencia)
            documento = tarjeta.documento
            lectura = lecturas[tarjeta.indice]
        } catch let error as ProblemaLectura {
            problema = error
        } catch {
            problema = .noEsTarjeta
        }
        let textos = DetectorTexto().detectar(imagen)
        let zonas = ProponedorZonas.proponer(
            lecturas: lecturas, textos: textos ?? [], documento: documento, tamano: imagen.tamano
        )
        return AnalisisTarjeta(
            imagen: imagen, lecturas: lecturas, documento: documento, lectura: lectura, problema: problema,
            textos: textos ?? [], textoDisponible: textos != nil, zonas: zonas
        )
    }

    /// Abre una imagen o un PDF y lo analiza en segundo plano.
    /// - Throws: `ErrorImportacion` si el archivo no se puede abrir.
    public static func analizar(datos: Data, referencia: Date = Date()) async throws -> AnalisisTarjeta {
        try await Task.detached(priority: .userInitiated) {
            try analizarAhora(datos: datos, referencia: referencia)
        }.value
    }

    /// Páginas de un PDF en las que se busca la tarjeta.
    static let paginasMaximas = 12

    /// Síncrono. En un PDF de varias páginas elige la primera que lleve una tarjeta de embarque.
    /// - Throws: `ErrorImportacion`.
    public static func analizarAhora(
        datos: Data, ladoMaximo: Int = ImagenTarjeta.ladoMaximo, referencia: Date = Date()
    ) throws -> AnalisisTarjeta {
        let total = ClasificadorLectura.esPDF(datos) ? ImportadorPDF.paginas(datos) : 1
        guard total > 1 else {
            return analizar(try ImagenTarjeta(datos: datos, ladoMaximo: ladoMaximo), referencia: referencia)
        }
        var elegida = 1
        for numero in 1...min(total, paginasMaximas) {
            let esLaTarjeta = autoreleasepool {
                guard let imagen = try? ImportadorPDF.pagina(numero, de: datos, ladoMaximo: ladoMaximo) else { return false }
                return LectorCodigos(exhaustivo: false).leer(imagen).contains { BCBPDecodificador.esTarjeta($0.carga) }
            }
            if esLaTarjeta { elegida = numero; break }
        }
        var analisis = analizar(
            try ImportadorPDF.pagina(elegida, de: datos, ladoMaximo: ladoMaximo), referencia: referencia)
        analisis.pagina = (elegida, total)
        return analisis
    }
}

/// Relee la imagen **ya exportada** y dice si queda algo legible (PLAN 7, regla 5).
public struct Verificador: Sendable {
    public init() {}

    /// Síncrono y lento: llámalo fuera del hilo principal o usa `Publicador`.
    /// - Parameters:
    ///   - datos: el archivo exportado, tal como se va a compartir.
    ///   - documento: la tarjeta, para saber qué valores buscar en el texto. Sin ella solo se buscan códigos.
    ///   - letraPequena: el texto se busca igual, pero no encontrar nada no cuenta como comprobado.
    public func verificar(datos: Data, documento: BCBPDocumento?, letraPequena: Bool = false) -> ResultadoVerificacion {
        let metadatos = Metadatos.encontrados(en: datos)
        guard let imagen = try? ImagenTarjeta(datos: datos) else {
            return ResultadoVerificacion(metadatos: metadatos, textoComprobado: false, codigoComprobado: false)
        }
        var resultado = verificar(imagen: imagen, documento: documento, metadatos: metadatos)
        if letraPequena { resultado.textoComprobado = false }
        return resultado
    }

    public func verificar(
        imagen: ImagenTarjeta, documento: BCBPDocumento?, metadatos: [String] = []
    ) -> ResultadoVerificacion {
        let codigos = LectorCodigos().leerConDetalle(imagen)
        let textos = DetectorTexto().detectar(imagen)
        return EvaluadorVerificacion.evaluar(
            lecturas: codigos.lecturas, textos: textos ?? [], documento: documento,
            tamano: imagen.tamano, metadatos: metadatos,
            textoComprobado: textos != nil, codigoComprobado: codigos.ejecutado
        )
    }
}

/// La versión publicable: tapar, codificar sin metadatos y verificar el archivo resultante.
public struct Publicacion: Sendable {
    /// El archivo listo para compartir.
    public let datos: Data
    public let formato: FormatoExportacion
    /// La imagen tapada, para la vista previa.
    public let imagen: ImagenTarjeta
    /// Si `verificacion.limpio` es `false`, la interfaz debe pedir confirmación expresa antes de compartir.
    public let verificacion: ResultadoVerificacion
}

public enum ErrorPublicacion: Error, Equatable, Sendable {
    /// No se pudo dibujar o codificar la imagen (falta de memoria, normalmente).
    case sinImagen
}

public enum Publicador {
    /// Síncrono y lento: llámalo fuera del hilo principal o usa la variante `async`.
    /// - Throws: `ErrorPublicacion`.
    public static func publicarAhora(
        _ imagen: ImagenTarjeta, zonas: [ZonaTapada], documento: BCBPDocumento?,
        formato: FormatoExportacion = .jpeg(calidad: 0.92), trama: Bool = true, letraPequena: Bool = false
    ) throws -> Publicacion {
        guard let tapada = Renderizador.tapar(imagen, zonas: zonas, trama: trama),
              let datos = Renderizador.codificar(tapada, formato: formato) else {
            throw ErrorPublicacion.sinImagen
        }
        let verificacion = Verificador().verificar(datos: datos, documento: documento, letraPequena: letraPequena)
        return Publicacion(datos: datos, formato: formato, imagen: tapada, verificacion: verificacion)
    }

    /// Tapa, codifica y verifica en segundo plano.
    /// - Throws: `ErrorPublicacion`.
    public static func publicar(
        _ imagen: ImagenTarjeta, zonas: [ZonaTapada], documento: BCBPDocumento?,
        formato: FormatoExportacion = .jpeg(calidad: 0.92), trama: Bool = true, letraPequena: Bool = false
    ) async throws -> Publicacion {
        try await Task.detached(priority: .userInitiated) {
            try publicarAhora(imagen, zonas: zonas, documento: documento, formato: formato, trama: trama, letraPequena: letraPequena)
        }.value
    }

    // MARK: Temporales de exportación

    private static var carpetaTemporal: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("CelosiaExportacion", isDirectory: true)
    }

    private static var opcionesDeEscritura: Data.WritingOptions {
        #if os(iOS)
        [.atomic, .completeFileProtectionUnlessOpen]
        #else
        [.atomic]
        #endif
    }

    /// Escribe el archivo en `tmp` para la hoja de compartir. El nombre no lleva ningún dato de la tarjeta.
    public static func escribirTemporal(_ publicacion: Publicacion) throws -> URL {
        let carpeta = carpetaTemporal.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        let url = carpeta.appendingPathComponent("tarjeta-tapada." + publicacion.formato.extensionDeArchivo)
        try publicacion.datos.write(to: url, options: opcionesDeEscritura)
        return url
    }

    /// Borra todos los temporales de exportación. Llámalo al cerrar la pantalla de exportación.
    public static func borrarTemporales() {
        try? FileManager.default.removeItem(at: carpetaTemporal)
    }
}
#endif
