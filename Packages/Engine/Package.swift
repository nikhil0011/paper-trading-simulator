// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Engine",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "Engine", targets: ["Engine"])],
    dependencies: [.package(path: "../Model")],
    targets: [
        .target(
            name: "Engine",
            dependencies: [.product(name: "Model", package: "Model")]
        ),
        .testTarget(name: "EngineTests", dependencies: ["Engine"]),
    ]
)
