// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ImhotepFrancoArab",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "ImhotepFrancoArabKit",
            targets: ["ImhotepFrancoArabKit"]
        ),
        .executable(
            name: "ImhotepFrancoArab",
            targets: ["ImhotepFrancoArab"]
        )
    ],
    targets: [
        .systemLibrary(
            name: "CImhotepCore",
            path: "Sources/CImhotepCore"
        ),
        .target(
            name: "ImhotepFrancoArabKit",
            dependencies: ["CImhotepCore"],
            path: "Sources/ImhotepFrancoArabKit",
            linkerSettings: [
                .unsafeFlags([
                    "-L../core/target/release",
                    "-limhotep_core"
                ])
            ]
        ),
        .executableTarget(
            name: "ImhotepFrancoArab",
            dependencies: ["ImhotepFrancoArabKit"],
            path: "Sources/ImhotepFrancoArab",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .executableTarget(
            name: "ImhotepSelfTest",
            dependencies: ["ImhotepFrancoArabKit"],
            path: "Sources/ImhotepSelfTest"
        )
    ]
)
