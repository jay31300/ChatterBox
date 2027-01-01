// swift-tools-version: 6.2
import PackageDescription

// Core, TestKit, Cloud and Store build on Linux as well, so logic can be tested without a Mac.
// Everything that touches Apple frameworks lives in targets that are only declared on macOS.

var products: [Product] = [
    .library(name: "ChatterBoxCore", targets: ["ChatterBoxCore"]),
]
var dependencies: [Package.Dependency] = []
var targets: [Target] = [
    .target(name: "ChatterBoxCore"),
    .target(name: "ChatterBoxTestKit", dependencies: ["ChatterBoxCore"]),
    .target(name: "ChatterBoxCloud", dependencies: ["ChatterBoxCore"]),
    .target(name: "ChatterBoxModels", dependencies: ["ChatterBoxCore", "ChatterBoxCloud"]),
    .systemLibrary(name: "CSQLite", path: "Sources/CSQLite", providers: [.apt(["libsqlite3-dev"])]),
    .target(name: "ChatterBoxStore", dependencies: ["ChatterBoxCore", "CSQLite"]),
    .testTarget(name: "ChatterBoxCoreTests", dependencies: ["ChatterBoxCore", "ChatterBoxTestKit"]),
    .testTarget(name: "ChatterBoxCloudTests", dependencies: ["ChatterBoxCloud", "ChatterBoxTestKit"]),
    .testTarget(name: "ChatterBoxModelsTests", dependencies: ["ChatterBoxModels", "ChatterBoxTestKit"]),
    .testTarget(name: "ChatterBoxStoreTests", dependencies: ["ChatterBoxStore", "ChatterBoxTestKit"]),
]

#if os(macOS)
dependencies += [
    // Opting out of its text-to-speech and speaker features keeps the app small.
    .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.8", traits: []),
]
products += [
    .executable(name: "ChatterBox", targets: ["ChatterBox"]),
    .executable(name: "PermissionProbe", targets: ["PermissionProbe"]),
]
targets += [
    .target(name: "ChatterBoxMac", dependencies: ["ChatterBoxCore"]),
    .target(name: "ChatterBoxSpeech",
            dependencies: ["ChatterBoxCore", .product(name: "FluidAudio", package: "FluidAudio")]),
    .target(name: "ChatterBoxLocal", dependencies: ["ChatterBoxCore", "llama"]),
    .binaryTarget(
        name: "llama",
        url: "https://github.com/ggml-org/llama.cpp/releases/download/b13880/llama-b13880-xcframework.zip",
        checksum: "45b4904a0a7c7b6fa3370121d16a6062772ee563154ee1bf91b79aee3405a44f"),
    .testTarget(name: "ChatterBoxSpeechTests", dependencies: ["ChatterBoxSpeech"]),
    .testTarget(name: "ChatterBoxLocalTests", dependencies: ["ChatterBoxLocal"]),
    .executableTarget(
        name: "ChatterBox",
        dependencies: ["ChatterBoxCore", "ChatterBoxCloud", "ChatterBoxStore", "ChatterBoxModels", "ChatterBoxMac",
                       "ChatterBoxSpeech", "ChatterBoxLocal"]),
    .testTarget(name: "ChatterBoxAppTests", dependencies: ["ChatterBox", "ChatterBoxTestKit"]),
    .executableTarget(name: "PermissionProbe", dependencies: ["ChatterBoxMac"]),
    .testTarget(name: "ChatterBoxMacTests", dependencies: ["ChatterBoxMac", "ChatterBoxTestKit"]),
]
#endif

let package = Package(
    name: "ChatterBox",
    platforms: [.macOS(.v15)],
    products: products,
    dependencies: dependencies,
    targets: targets,
    swiftLanguageModes: [.v6]
)
