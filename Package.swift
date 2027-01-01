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
    .target(name: "ChatterBoxStore", dependencies: ["ChatterBoxCore"], linkerSettings: [.linkedLibrary("sqlite3")]),
    .testTarget(name: "ChatterBoxCoreTests", dependencies: ["ChatterBoxCore", "ChatterBoxTestKit"]),
    .testTarget(name: "ChatterBoxCloudTests", dependencies: ["ChatterBoxCloud", "ChatterBoxTestKit"]),
    .testTarget(name: "ChatterBoxStoreTests", dependencies: ["ChatterBoxStore", "ChatterBoxTestKit"]),
]

#if os(macOS)
products += [
    .executable(name: "PermissionProbe", targets: ["PermissionProbe"]),
]
targets += [
    .target(name: "ChatterBoxMac", dependencies: ["ChatterBoxCore"]),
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
