// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "InkDesk",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "InkDesk", targets: ["InkDesk"])],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.21")
    ],
    targets: [
        .target(
            name: "InkDeskCore",
            dependencies: [.product(name: "ZIPFoundation", package: "ZIPFoundation")],
            resources: [.process("Resources")],
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .executableTarget(name: "InkDesk", dependencies: ["InkDeskCore"]),
        .testTarget(name: "InkDeskTests", dependencies: ["InkDesk", "InkDeskCore"]),
        .testTarget(
            name: "InkDeskCoreTests",
            dependencies: ["InkDeskCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
