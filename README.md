# Celosía

App de iPhone que lee el código de barras de tu **tarjeta de embarque** (formato estándar IATA
BCBP), te explica campo a campo qué datos lleva y qué podría hacer alguien con ellos, y te ayuda
a crear una versión tapada antes de publicar la foto.

Gratis, sin cuentas, sin analítica y sin conexión a internet. Español e inglés.

> **Estado: MVP completo, en pruebas.** Lee la tarjeta (cámara, foto, archivo, texto o muestra),
> explica cada campo, tapa la imagen, la vuelve a leer antes de dejar compartirla y guarda un
> historial opcional. El escáner con cámara no se ha probado aún en un iPhone real.

Celosía no está afiliada a IATA ni a ninguna aerolínea. «IATA» y «BCBP» se usan solo para
describir el formato.

## Qué no hace

- No consulta la reserva ni el estado del vuelo: no usa la red.
- No sirve para embarcar ni añade tarjetas a Wallet.
- No crea, copia ni modifica tarjetas de embarque.
- No promete anonimato: tapa lo que detecta y lo que tú marcas. Se le puede escapar un segundo código borroso
  o un nombre distinto del que lleva el código, y no busca DNI, pasaportes, correos ni teléfonos.

## Estructura

| Ruta | Qué es |
|---|---|
| `project.yml` | Proyecto de XcodeGen. El `.xcodeproj` se genera y no se guarda en git |
| `Celosia/` | App SwiftUI (iOS 17, solo iPhone). `Recursos/` lleva las muestras, los recursos gráficos, `InfoPlist.xcstrings` y `PrivacyInfo.xcprivacy` |
| `CelosiaCompartir/` | Extensión de compartir: resumen, editor y exportación sin salir de la otra app |
| `Compartido/` | Tema, componentes, textos y pantallas que usan la app y la extensión |
| `Paquetes/CelosiaKit/` | Paquete Swift local con el núcleo (BCBP, lectura con Vision, tapado, verificador, historial) y sus pruebas |
| `CelosiaTests/`, `CelosiaUITests/` | Pruebas unitarias de la app y pruebas de interfaz |
| `Pruebas/escenas/` | Fotogramas simulados de la cámara, con lo que debe leerse en cada uno |
| `Diseno/` | Icono y su generador, y capturas de la ficha |
| `.github/workflows/ci.yml` | Compila para el simulador y pasa las pruebas en `macos-26` |
| `.github/workflows/release.yml` | Compila en Release sin firmar y comprueba argumentos de prueba, extensión y privacidad |
| `.github/workflows/capturas.yml` | Capturas de la ficha, a mano |
| `docs/` | Política de privacidad y soporte (GitHub Pages) |
| `.github/workflows/iphone-lab.yml` | Abre la app en un iPhone simulado para verla desde el navegador |

Identificadores: `com.brighouse.celosia` (app) y `com.brighouse.celosia.compartir` (extensión).

## Compilar

Hace falta un Mac con Xcode 26 y [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
swift test --package-path Paquetes/CelosiaKit
xcodegen generate
xcodebuild test -project Celosia.xcodeproj -scheme Celosia \
  -destination 'platform=iOS Simulator,name=iPhone 13'
```

Sin Mac: cada push a `main` lanza el flujo `ci` en GitHub Actions.

## Datos de prueba

Las tarjetas de muestra (aerolínea incluida) y los vectores de las pruebas son inventados, salvo los dos ejemplos
públicos de la *BCBP Implementation Guide* de IATA, que solo se usan en las pruebas.

Las ciudades de los aeropuertos (`Compartido/Recursos/aeropuertos.json`) salen de
[OurAirports](https://ourairports.com/data/), dominio público, y de Wikidata, CC0, con `herramientas/generar_aeropuertos.py`.

El icono parte del código de barras de [Lucide](https://lucide.dev) (ISC). Las tarjetas de muestra usan Inter y B612
(SIL OFL 1.1, con su licencia en `herramientas/fuentes/`) y un avión de [Phosphor Icons](https://phosphoricons.com) (MIT).

## Licencia

Código bajo licencia MIT (ver `LICENSE`).
