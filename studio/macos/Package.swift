// swift-tools-version: 6.0
import PackageDescription

// The Rust static library is built by scripts/build-studio.sh, which also
// passes its folder to the linker (-Xlinker -L…). Building this package
// alone with `swift build` therefore fails at link time, on purpose: there is
// one supported way to build Studio.
let package = Package(
    name: "D2OStudio",
    platforms: [.macOS(.v14)],
    targets: [
        .systemLibrary(name: "CD2OEngine", path: "EngineBridge/CD2OEngine"),
        .target(
            name: "EngineBridge",
            dependencies: ["CD2OEngine"],
            path: "EngineBridge/Sources",
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("Foundation"),
                .linkedLibrary("iconv"),
                .linkedLibrary("objc"),
            ]
        ),
        .executableTarget(
            name: "D2OStudio",
            dependencies: ["EngineBridge"],
            path: ".",
            exclude: ["EngineBridge", "Tests", "Resources"],
            sources: ["App", "Viewport", "Workspace"]
        ),
        .testTarget(
            name: "EngineBridgeTests",
            dependencies: ["EngineBridge"],
            path: "Tests/EngineBridgeTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
