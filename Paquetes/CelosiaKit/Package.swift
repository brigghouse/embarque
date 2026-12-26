// swift-tools-version: 6.0
import PackageDescription

// Núcleo de Celosía: decodificador BCBP y, más adelante, lectura de códigos, tapado y catálogo
// de campos. La parte BCBP usa solo Foundation: sin UIKit, sin SwiftUI y sin red.
let package = Package(
    name: "CelosiaKit",
    defaultLocalization: "es",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "CelosiaKit", targets: ["CelosiaKit"])
    ],
    targets: [
        .target(name: "CelosiaKit"),
        .testTarget(name: "CelosiaKitTests", dependencies: ["CelosiaKit"], resources: [.copy("Adversas")])
    ]
)
