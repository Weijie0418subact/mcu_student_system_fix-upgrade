// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "McuPortalHelperMac",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "McuPortalHelperMac", targets: ["McuPortalHelperMac"])
    ],
    targets: [
        .executableTarget(name: "McuPortalHelperMac"),
        .testTarget(
            name: "McuPortalHelperMacTests",
            dependencies: ["McuPortalHelperMac"]
        )
    ]
)
