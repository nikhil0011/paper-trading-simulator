// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Model",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "Model", targets: ["Model"])],
    targets: [
        .target(name: "Model"),
        .testTarget(name: "ModelTests", dependencies: ["Model"]),
    ]
)
