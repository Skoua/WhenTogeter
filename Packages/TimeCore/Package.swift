// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TimeCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(name: "TimeCore", targets: ["TimeCore"]),
    ],
    targets: [
        .target(name: "TimeCore"),
        .testTarget(name: "TimeCoreTests", dependencies: ["TimeCore"]),
    ],
    swiftLanguageModes: [.v6]
)
