// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DisciplineCore",
    platforms: [.macOS(.v15)],
    products: [.library(name: "DisciplineCore", targets: ["DisciplineCore"])],
    targets: [
        .target(name: "DisciplineCore"),
        .testTarget(
            name: "DisciplineCoreTests",
            dependencies: ["DisciplineCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
