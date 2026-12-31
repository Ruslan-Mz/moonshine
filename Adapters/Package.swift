// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Adapters",
  platforms: [.macOS(.v15), .iOS(.v18)],
  products: [
    .library(name: "OmniFocusAdapter", targets: ["OmniFocusAdapter"]),
    .library(name: "ObsidianAdapter", targets: ["ObsidianAdapter"]),
    .library(name: "SQLiteStore", targets: ["SQLiteStore"]),
    .library(name: "CalendarAdapter", targets: ["CalendarAdapter"]),
    // The hours workbook (X4); the app links it with X4b.
    .library(name: "ExcelAdapter", targets: ["ExcelAdapter"]),
    // aTimeLogger's exports (AT); the app links it with AT-b.
    .library(name: "TimeLogAdapter", targets: ["TimeLogAdapter"]),
    // The model behind Log by text and its key; the app links both with LT3d.
    .library(name: "AIAdapter", targets: ["AIAdapter"]),
    .library(name: "AssistantKeychain", targets: ["AssistantKeychain"]),
  ],
  dependencies: [
    .package(path: "../MoonShineCore"),
    .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0"),
    .package(url: "https://github.com/jpsim/Yams.git", from: "6.0.0"),
    // The workbook reader (X1). CoreXLSX allows ZIPFoundation 0.9.11 ..< 0.10.0; ZIPFoundation is
    // also direct, for the bounded pre-read of the same bytes (phase 2, question 14).
    .package(url: "https://github.com/CoreOffice/CoreXLSX.git", .upToNextMinor(from: "0.14.2")),
    .package(url: "https://github.com/weichsel/ZIPFoundation.git", .upToNextMinor(from: "0.9.21")),
  ],
  targets: [
    // Bounded reads of files from outside the repository, shared by the workbook and Health readers.
    .target(name: "InputGuards"),
    .target(
      name: "ExcelAdapter",
      dependencies: [
        "InputGuards",
        .product(name: "MoonShineCore", package: "MoonShineCore"),
        .product(name: "CoreXLSX", package: "CoreXLSX"),
        .product(name: "ZIPFoundation", package: "ZIPFoundation"),
      ]),
    .target(
      name: "TimeLogAdapter",
      dependencies: [
        "InputGuards", .product(name: "MoonShineCore", package: "MoonShineCore"),
      ]),
    .target(
      name: "OmniFocusAdapter",
      dependencies: [.product(name: "MoonShineCore", package: "MoonShineCore")]),
    .target(
      name: "ObsidianAdapter",
      dependencies: [
        "InputGuards",
        .product(name: "MoonShineCore", package: "MoonShineCore"),
        .product(name: "Yams", package: "Yams"),
      ]),
    .target(
      name: "SQLiteStore",
      dependencies: [
        .product(name: "MoonShineCore", package: "MoonShineCore"),
        .product(name: "GRDB", package: "GRDB.swift"),
      ]),
    // EventKit, read-only (ADR-0012); only `SystemEventStore.swift` imports it.
    .target(
      name: "CalendarAdapter",
      dependencies: [.product(name: "MoonShineCore", package: "MoonShineCore")],
      // A file that does not import EventKit cannot call its members (the second-file case of
      // `scripts/check-calendar-isolation.test.mjs`).
      swiftSettings: [.enableUpcomingFeature("MemberImportVisibility")]),
    // The model behind Log by text (ADR-0005; LT3b). The only target that may use the network
    // (`scripts/check-network.mjs`).
    .target(
      name: "AIAdapter",
      dependencies: [.product(name: "MoonShineCore", package: "MoonShineCore")]),
    // The assistant's key in the login keychain (LT3c). Imports Security, which Core may not.
    .target(
      name: "AssistantKeychain",
      dependencies: [.product(name: "MoonShineCore", package: "MoonShineCore")]),
    // Measures the live import and checks the vault; prints counts and timings only.
    .executableTarget(
      name: "moonshine-import",
      dependencies: [
        "OmniFocusAdapter", "ObsidianAdapter", "SQLiteStore", "ExcelAdapter",
        "TimeLogAdapter", "AIAdapter", "AssistantKeychain",
        .product(name: "MoonShineCore", package: "MoonShineCore"),
      ]),
    .testTarget(name: "InputGuardsTests", dependencies: ["InputGuards"]),
    .testTarget(
      name: "AssistantKeychainTests",
      dependencies: ["AssistantKeychain"]),
    .testTarget(
      name: "AIAdapterTests",
      dependencies: ["AIAdapter", .product(name: "MoonShineCore", package: "MoonShineCore")]),
    .testTarget(
      name: "ExcelAdapterTests",
      dependencies: [
        "ExcelAdapter", "InputGuards", .product(name: "ZIPFoundation", package: "ZIPFoundation"),
        .product(name: "MoonShineCore", package: "MoonShineCore"),
      ]),
    .testTarget(
      name: "TimeLogAdapterTests",
      dependencies: [
        "TimeLogAdapter", "InputGuards", "ObsidianAdapter",
        .product(name: "MoonShineCore", package: "MoonShineCore"),
      ]),
    .testTarget(
      name: "OmniFocusAdapterTests",
      dependencies: [
        "OmniFocusAdapter",
        .product(name: "MoonShineCore", package: "MoonShineCore"),
        .product(name: "MoonShineFixtures", package: "MoonShineCore"),
      ]),
    .testTarget(
      name: "ObsidianAdapterTests",
      dependencies: [
        "ObsidianAdapter",
        .product(name: "MoonShineCore", package: "MoonShineCore"),
        .product(name: "MoonShineFixtures", package: "MoonShineCore"),
      ]),
    .testTarget(
      name: "CalendarAdapterTests",
      dependencies: ["CalendarAdapter", .product(name: "MoonShineCore", package: "MoonShineCore")]),
    .testTarget(
      name: "MoonShineImportTests",
      dependencies: [
        "moonshine-import", "SQLiteStore", "OmniFocusAdapter", "ObsidianAdapter", "ExcelAdapter",
        "TimeLogAdapter", "AIAdapter", "AssistantKeychain",
        .product(name: "MoonShineCore", package: "MoonShineCore"),
      ]),
    .testTarget(
      name: "SQLiteStoreTests",
      dependencies: [
        "SQLiteStore",
        "OmniFocusAdapter",
        .product(name: "MoonShineCore", package: "MoonShineCore"),
        .product(name: "MoonShineFixtures", package: "MoonShineCore"),
        .product(name: "GRDB", package: "GRDB.swift"),
      ]),
  ]
)
