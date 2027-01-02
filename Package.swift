// swift-tools-version: 6.2
import PackageDescription

// Core, TestKit, Cloud and Store build on Linux as well, so logic can be tested without a Mac.
// Everything that touches Apple frameworks lives in targets that are only declared on macOS.

var products: [Product] = [
    .library(name: "MockingJayCore", targets: ["MockingJayCore"]),
]
var dependencies: [Package.Dependency] = []
var targets: [Target] = [
    .target(name: "MockingJayCore"),
    .target(name: "MockingJayTestKit", dependencies: ["MockingJayCore"]),
    .target(name: "MockingJayCloud", dependencies: ["MockingJayCore"]),
    .target(name: "MockingJayModels", dependencies: ["MockingJayCore", "MockingJayCloud"]),
    .systemLibrary(name: "CSQLite", path: "Sources/CSQLite", providers: [.apt(["libsqlite3-dev"])]),
    .target(name: "MockingJayStore", dependencies: ["MockingJayCore", "CSQLite"]),
    .testTarget(name: "MockingJayCoreTests", dependencies: ["MockingJayCore", "MockingJayTestKit"]),
    .testTarget(name: "MockingJayCloudTests", dependencies: ["MockingJayCloud", "MockingJayTestKit"]),
    .testTarget(name: "MockingJayModelsTests", dependencies: ["MockingJayModels", "MockingJayTestKit"]),
    .testTarget(name: "MockingJayStoreTests", dependencies: ["MockingJayStore", "MockingJayTestKit"]),
]

#if os(macOS)
dependencies += [
    // Opting out of its text-to-speech and speaker features keeps the app small.
    .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.8", traits: []),
]
products += [
    .executable(name: "MockingJay", targets: ["MockingJay"]),
    .executable(name: "PermissionProbe", targets: ["PermissionProbe"]),
]
targets += [
    .target(name: "MockingJayMac", dependencies: ["MockingJayCore"]),
    .target(name: "MockingJaySpeech",
            dependencies: ["MockingJayCore", .product(name: "FluidAudio", package: "FluidAudio")]),
    .target(name: "MockingJayLocal", dependencies: ["MockingJayCore", "llama"]),
    .binaryTarget(
        name: "llama",
        url: "https://github.com/ggml-org/llama.cpp/releases/download/b13880/llama-b13880-xcframework.zip",
        checksum: "45b4904a0a7c7b6fa3370121d16a6062772ee563154ee1bf91b79aee3405a44f"),
    .testTarget(name: "MockingJaySpeechTests", dependencies: ["MockingJaySpeech"]),
    .testTarget(name: "MockingJayLocalTests", dependencies: ["MockingJayLocal"]),
    .executableTarget(
        name: "MockingJay",
        dependencies: ["MockingJayCore", "MockingJayCloud", "MockingJayStore", "MockingJayModels", "MockingJayMac",
                       "MockingJaySpeech", "MockingJayLocal"]),
    .testTarget(name: "MockingJayAppTests", dependencies: ["MockingJay", "MockingJayTestKit"]),
    .executableTarget(name: "PermissionProbe", dependencies: ["MockingJayMac"]),
    .testTarget(name: "MockingJayMacTests", dependencies: ["MockingJayMac", "MockingJayTestKit"]),
]
#endif

let package = Package(
    name: "MockingJay",
    platforms: [.macOS(.v15)],
    products: products,
    dependencies: dependencies,
    targets: targets,
    swiftLanguageModes: [.v6]
)
