// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TendUI",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "TendUI", targets: ["TendUI"])],
    targets: [
        .target(name: "TendUI", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "TendUITests", dependencies: ["TendUI"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
