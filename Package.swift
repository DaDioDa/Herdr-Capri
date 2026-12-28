// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HerdrNotch",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "HerdrNotchCore", targets: ["HerdrNotchCore"]),
        .executable(name: "herdr-notch", targets: ["HerdrNotchApp"])
    ],
    targets: [
        .target(name: "HerdrNotchCore"),
        .executableTarget(
            name: "HerdrNotchApp",
            dependencies: ["HerdrNotchCore"],
            resources: [.copy("Resources")]
        ),
        .testTarget(
            name: "HerdrNotchCoreTests",
            dependencies: ["HerdrNotchCore"],
            path: "tests/HerdrNotchCoreTests"
        )
    ]
)
