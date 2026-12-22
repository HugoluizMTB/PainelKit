// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "PainelKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "PainelKit", targets: ["PainelKit"]),
        .executable(name: "PainelGallery", targets: ["PainelGallery"])
    ],
    targets: [
        .target(name: "PainelKit"),
        .executableTarget(name: "PainelGallery", dependencies: ["PainelKit"]),
        .testTarget(name: "PainelKitTests", dependencies: ["PainelKit"])
    ]
)
