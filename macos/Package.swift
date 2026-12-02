// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "OffWorkCountdownMac", platforms: [.macOS(.v13)],
    products: [.executable(name: "OffWorkCountdown", targets: ["OffWorkCountdownMac"])],
    targets: [.executableTarget(name: "OffWorkCountdownMac"),
              .testTarget(name: "OffWorkCountdownMacTests", dependencies: ["OffWorkCountdownMac"])])
