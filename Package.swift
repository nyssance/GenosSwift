// swift-tools-version: 6.4
import PackageDescription

/// Approachable concurrency (Swift 6.2): nonisolated async functions run on the
/// caller's actor unless marked `@concurrent` (SE-0461), and conformances of
/// main-actor types may themselves be main-actor isolated (SE-0470). Warnings are
/// errors for this package's own targets; SwiftPM ignores warning control for
/// remote dependencies (SE-0480), so consumers are unaffected.
let swiftSettings: [SwiftSetting] = [
  .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  .enableUpcomingFeature("InferIsolatedConformances"),
  .treatAllWarnings(as: .error),
]

let package = Package(
  name: "Genos",
  defaultLocalization: "en",
  platforms: [.iOS(.v26)],
  products: [
    .library(name: "Genos", targets: ["Genos"])
  ],
  dependencies: [
    // Markdown rendering (GFM) with Prism code highlighting: Textual, the successor of
    // MarkdownUI. Genos for Android renders the same with multiplatform-markdown-renderer
    // (m3 + code).
    .package(url: "https://github.com/gonzalezreal/textual", from: "0.5.0"),
  ],
  targets: [
    .target(
      name: "Genos",
      dependencies: [
        .product(name: "Textual", package: "textual"),
      ],
      swiftSettings: swiftSettings),
    .testTarget(name: "GenosTests", dependencies: ["Genos"], swiftSettings: swiftSettings),
  ]
)
