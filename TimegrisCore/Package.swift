// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "TimegrisCore",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "TimegrisCore", targets: ["TimegrisCore"]),
    ],
    targets: [
        .target(name: "TimegrisCore"),
        .testTarget(name: "TimegrisCoreTests", dependencies: ["TimegrisCore"]),
    ]
)
