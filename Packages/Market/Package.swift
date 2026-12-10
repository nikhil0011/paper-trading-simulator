// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Market",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "Market", targets: ["Market"])],
    dependencies: [.package(path: "../Model")],
    targets: [
        .target(
            name: "Market",
            dependencies: [.product(name: "Model", package: "Model")]
        ),
        .testTarget(name: "MarketTests", dependencies: ["Market"]),
    ]
)
