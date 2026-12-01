// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "ocrstudiosdk_flutter",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(
            name: "ocrstudiosdk-flutter",
            targets: ["ocrstudiosdk_flutter", "cocrstudiosdk"]
        )
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .binaryTarget(
            name: "cocrstudiosdk",
            path: "cocrstudiosdk.xcframework"
        ),
        .target(
            name: "ocrstudiosdk_flutter",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                "cocrstudiosdk"
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy"),
            ],
            linkerSettings: [
                .linkedLibrary("c++"),
                .linkedFramework("ImageIO"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreFoundation"),
                // The C API is referenced only via FFI (dlsym), so the linker
                // would drop every archive member. The vendored static library
                // contains an anchor object taking the address of each exported
                // COCRStudioSDK* function; -u pulls it in, and its references
                // pull the whole C API into the plugin framework.
                .unsafeFlags(["-Wl,-u,_ocrstudiosdk_c_api_anchor"])
            ]
        )
    ]
)
