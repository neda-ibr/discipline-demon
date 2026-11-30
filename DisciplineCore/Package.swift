// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DisciplineCore",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "DisciplineCore", targets: ["DisciplineCore"]),
        .library(name: "DisciplineStore", targets: ["DisciplineStore"]),
    ],
    targets: [
        .target(name: "DisciplineCore"),
        // SwiftData models and the store the app reads and writes through.
        .target(name: "DisciplineStore", dependencies: ["DisciplineCore"]),
        .testTarget(name: "DisciplineStoreTests", dependencies: ["DisciplineStore"]),
        .testTarget(
            name: "DisciplineCoreTests",
            dependencies: ["DisciplineCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
