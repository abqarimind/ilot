// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Ilot",
  platforms: [.macOS(.v15)],
  targets: [
    .target(name: "IlotCore"),
    .executableTarget(
      name: "Ilot",
      dependencies: ["IlotCore"],
      swiftSettings: [.defaultIsolation(MainActor.self)]
    ),
    .testTarget(name: "IlotCoreTests", dependencies: ["IlotCore"]),
  ]
)
