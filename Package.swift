// swift-tools-version: 6.4
import PackageDescription

let package = Package(
  name: "Drawbridge",
  platforms: [.macOS("27.0")],
  products: [
    .library(name: "DrawbridgeKit", targets: ["DrawbridgeKit"]),
    .library(name: "Inspector", targets: ["Inspector"]),
    .executable(name: "drawbridge", targets: ["DrawbridgeCLI"]),
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
    .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.12.1"),
    .package(url: "https://github.com/brandonbloom/SwiftBook.git", exact: "0.9.2"),
  ],
  targets: [
    .target(name: "DrawbridgeKit"),
    .target(name: "Publication"),
    .target(name: "Scrubbing"),
    .target(name: "CalendarViews", dependencies: ["Scrubbing"]),
    .target(
      name: "Fixtures",
      dependencies: [
        "Publication", "Scrubbing", "CalendarViews", .product(name: "GRDB", package: "GRDB.swift"),
      ]),
    .target(name: "Inspector", dependencies: ["Fixtures", "Publication", "Scrubbing"]),
    .executableTarget(
      name: "DrawbridgeCLI",
      dependencies: [
        "Fixtures", "Publication", "Scrubbing",
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
      ]),
    .testTarget(name: "DrawbridgeKitTests", dependencies: ["DrawbridgeKit"]),
    .testTarget(
      name: "PublicationTests",
      dependencies: ["Fixtures", "Publication", "Scrubbing", "CalendarViews"]),
  ]
)
