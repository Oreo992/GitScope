// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GitScope",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "GitScope", targets: ["GitScopeApp"]),
        .library(name: "GitScopeCore", targets: ["GitScopeCore"]),
        .library(name: "GitScopeUI", targets: ["GitScopeUI"])
    ],
    targets: [
        .executableTarget(
            name: "GitScopeApp",
            dependencies: ["GitScopeCore", "GitScopeUI"]
        ),
        .target(
            name: "GitScopeUI",
            dependencies: ["GitScopeCore"]
        ),
        .target(
            name: "GitScopeCore"
        ),
        .testTarget(
            name: "GitScopeCoreTests",
            dependencies: ["GitScopeCore"]
        )
    ]
)
