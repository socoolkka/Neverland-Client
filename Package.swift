// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NeverlandClient",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "NeverlandCore", targets: ["NeverlandCore"])],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", from: "0.9.0")
    ],
    targets: [
        .target(
            name: "NeverlandCore",
            dependencies: [.product(name: "ZIPFoundation", package: "ZIPFoundation")]
        ),
        .testTarget(name: "NeverlandCoreTests", dependencies: ["NeverlandCore"])
    ]
)
