# Celosía

App de iPhone que lee el código de barras de tu **tarjeta de embarque** (formato estándar IATA
BCBP), te explica campo a campo qué datos lleva y qué podría hacer alguien con ellos, y te ayuda
a crear una versión tapada antes de publicar la foto.

Gratis, sin cuentas, sin analítica y sin conexión a internet. Español e inglés.

> **Estado: esqueleto.** La app arranca y muestra la pantalla de inicio. El núcleo ya decodifica
> el formato BCBP; todavía no hay escáner, explicación de campos ni editor.

Celosía no está afiliada a IATA ni a ninguna aerolínea. «IATA» y «BCBP» se usan solo para
describir el formato.

## Qué no hace

- No consulta la reserva ni el estado del vuelo: no usa la red.
- No sirve para embarcar ni añade tarjetas a Wallet.
- No promete anonimato: tapa lo que detecta y lo que tú marcas.

## Estructura

| Ruta | Qué es |
|---|---|
| `project.yml` | Proyecto de XcodeGen. El `.xcodeproj` se genera y no se guarda en git |
| `Celosia/` | App SwiftUI (iOS 17, solo iPhone). `Recursos/` lleva los textos (`Localizable.xcstrings`, `InfoPlist.xcstrings`), los recursos gráficos y `PrivacyInfo.xcprivacy` |
| `CelosiaCompartir/` | Extensión de compartir (esqueleto) |
| `Paquetes/CelosiaKit/` | Paquete Swift local con el núcleo (decodificador BCBP) y sus pruebas |
| `CelosiaTests/`, `CelosiaUITests/` | Pruebas unitarias de la app y pruebas de interfaz |
| `Diseno/` | Material del diseño |
| `.github/workflows/ci.yml` | Compila para el simulador y pasa las pruebas en `macos-26` |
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

Las tarjetas de muestra y los vectores de las pruebas son inventados, salvo los dos ejemplos
públicos de la *BCBP Implementation Guide* de IATA, que solo se usan en las pruebas.

## Licencia

Código bajo licencia MIT (ver `LICENSE`).
