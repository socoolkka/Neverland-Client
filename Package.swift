// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NeverlandClient",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "NeverlandCore", targets: ["NeverlandCore"])],
    targets: [
        .target(name: "NeverlandCore"),
        .testTarget(name: "NeverlandCoreTests", dependencies: ["NeverlandCore"])
    ]
)
