// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NotchStudio",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "NotchStudio", targets: ["NotchStudio"])
    ],
    targets: [
        .executableTarget(
            name: "NotchStudio",
            path: "Sources/NotchStudio",
            linkerSettings: [
                // Embeds Supporting/Info.plist into the binary, so the app has a bundle
                // identifier and permission descriptions even when run straight from Xcode.
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "\(Context.packageDirectory)/Supporting/Info.plist",
                ])
            ]
        ),
        .testTarget(
            name: "NotchStudioTests",
            dependencies: ["NotchStudio"],
            path: "Tests/NotchStudioTests"
        ),
    ]
)
