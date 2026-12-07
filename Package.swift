// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SSHDesk",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "SSHDesk", targets: ["SSHDesk"])
    ],
    targets: [
        .executableTarget(name: "SSHDesk")
    ]
)
