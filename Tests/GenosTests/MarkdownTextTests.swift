// SPDX-FileCopyrightText: 2018-2026 NY <nyssance@icloud.com>
// SPDX-License-Identifier: Apache-2.0

import SwiftUI
import Testing
import Textual
import UIKit

@testable import Genos

/// GFM rendering, checked twice per feature: the parser output carries the feature's
/// structure with exactly the visible characters, and the hosted `MarkdownText` draws
/// different pixels than a plain paragraph of those same characters.
@MainActor
@Suite(.serialized)
struct MarkdownTextTests {
  @Test func renderingIsDeterministic() async throws {
    let first = try await RenderedMarkdown("Same text").settled()
    let second = try await RenderedMarkdown("Same text").settled()
    #expect(first == second)
  }

  @Test(arguments: GFMFeature.all)
  func rendersFeature(_ feature: GFMFeature) async throws {
    let parsed = try GitHubFlavoredMarkdownParser().attributedString(for: feature.markdown)
    #expect(String(parsed.characters) == feature.visibleText)
    #expect(feature.isParsed(parsed))

    let plain = try await RenderedMarkdown(feature.visibleText).settled()
    _ = try await RenderedMarkdown(feature.markdown).waitUntil { !$0.isBlank && $0 != plain }
  }

  /// A checkbox is drawn in front of the item, and checked differs from unchecked.
  @Test func rendersTaskCheckboxes() async throws {
    let item = try await RenderedMarkdown("- item").settled()
    let unchecked = try await RenderedMarkdown("- [ ] item").waitUntil {
      !$0.isBlank && $0 != item
    }
    _ = try await RenderedMarkdown("- [x] item").waitUntil {
      !$0.isBlank && $0 != unchecked && $0 != item
    }
  }

  @Test func keepsTaskMarkerLiteralOutsideListItems() throws {
    let parsed = try GitHubFlavoredMarkdownParser().attributedString(for: "[ ] not a task")
    #expect(String(parsed.characters) == "[ ] not a task")
  }

  @Test(arguments: [ColorScheme.light, .dark])
  func highlightsFencedCode(colorScheme: ColorScheme) async throws {
    let code = "struct Answer { let value = 42 }"
    let parsed = try GitHubFlavoredMarkdownParser().attributedString(
      for: "```swift\n\(code)\n```")
    #expect(
      parsed.runs.first?.presentationIntent?.components.first?.kind
        == .codeBlock(languageHint: "swift"))

    let unhighlighted = try await RenderedMarkdown("```\n\(code)\n```", colorScheme: colorScheme)
      .settled()
    let highlighted = try await RenderedMarkdown("```swift\n\(code)\n```", colorScheme: colorScheme)
      .waitUntil { $0 != unhighlighted && $0.coloredPixelCount > unhighlighted.coloredPixelCount }
    #expect(highlighted.coloredPixelCount > 0)
  }

  @Test func rendersImage() async throws {
    let url = try Self.magentaPNG()
    let parsed = try GitHubFlavoredMarkdownParser().attributedString(for: "![dot](\(url))")
    #expect(parsed.runs.first?.imageURL == url)

    // The whole 40×40 pt image, drawn at the renderer's 2× scale.
    _ = try await RenderedMarkdown("![dot](\(url))").waitUntil {
      $0.pixelCount(red: 255, green: 0, blue: 255) == 80 * 80
    }
  }

  @Test func followsColorScheme() async throws {
    let markdown = "# Title\n\nBody with `code`.\n\n```swift\nlet answer = 42\n```"
    let light = try await RenderedMarkdown(markdown, colorScheme: .light).settled()
    let dark = try await RenderedMarkdown(markdown, colorScheme: .dark).settled()
    #expect(light.meanLuminance > 0.5)
    #expect(dark.meanLuminance < 0.5)
  }

  /// A 40×40 opaque sRGB magenta PNG in the temporary directory, a color no Textual
  /// style uses (the standard range keeps it exact; wide color would shift it).
  private static func magentaPNG() throws -> URL {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    format.preferredRange = .standard
    let image = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40), format: format)
      .image { context in
        UIColor(red: 1, green: 0, blue: 1, alpha: 1).setFill()
        context.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
      }
    let url = FileManager.default.temporaryDirectory
      .appending(path: "genos-markdown-\(UUID().uuidString).png")
    try #require(image.pngData()).write(to: url)
    return url
  }
}

/// One GFM feature: its Markdown, the characters it shows, and its parsed structure.
struct GFMFeature: Sendable, CustomTestStringConvertible {
  let name: String
  let markdown: String
  let visibleText: String
  let isParsed: @Sendable (AttributedString) -> Bool

  var testDescription: String { name }

  static let all: [GFMFeature] = [
    GFMFeature(name: "heading", markdown: "# Heading", visibleText: "Heading") {
      $0.hasBlock(.header(level: 1))
    },
    GFMFeature(name: "emphasis", markdown: "*emphasis*", visibleText: "emphasis") {
      $0.hasInline(.emphasized)
    },
    GFMFeature(name: "strong", markdown: "**strong**", visibleText: "strong") {
      $0.hasInline(.stronglyEmphasized)
    },
    GFMFeature(name: "strikethrough", markdown: "~~gone~~", visibleText: "gone") {
      $0.hasInline(.strikethrough)
    },
    GFMFeature(name: "link", markdown: "[link](https://example.com)", visibleText: "link") {
      $0.runs.contains { $0.link == URL(string: "https://example.com") }
    },
    GFMFeature(name: "inline code", markdown: "`code`", visibleText: "code") {
      $0.hasInline(.code)
    },
    GFMFeature(name: "unordered list", markdown: "- item", visibleText: "item") {
      $0.hasBlock(.unorderedList) && $0.hasBlock(.listItem(ordinal: 1))
    },
    GFMFeature(name: "ordered list", markdown: "1. item", visibleText: "item") {
      $0.hasBlock(.orderedList) && $0.hasBlock(.listItem(ordinal: 1))
    },
    GFMFeature(
      name: "task list", markdown: "- [ ] open\n- [x] done", visibleText: "\u{FFFC} open\u{FFFC} done"
    ) {
      $0.checkboxes == [false, true]
    },
    GFMFeature(
      name: "table", markdown: "| a | b |\n|---|---|\n| 1 | 2 |", visibleText: "ab12"
    ) {
      $0.hasBlock(.tableHeaderRow) && $0.hasBlock(.tableRow(rowIndex: 1))
        && $0.hasBlock(.tableCell(columnIndex: 1))
    },
    GFMFeature(name: "block quote", markdown: "> quote", visibleText: "quote") {
      $0.hasBlock(.blockQuote)
    },
    GFMFeature(name: "fenced code", markdown: "```\nlet x = 1\n```", visibleText: "let x = 1\n") {
      $0.hasBlock(.codeBlock(languageHint: nil))
    },
  ]
}

extension AttributedString {
  fileprivate func hasBlock(_ kind: PresentationIntent.Kind) -> Bool {
    runs.contains { $0.presentationIntent?.components.contains { $0.kind == kind } == true }
  }

  fileprivate func hasInline(_ intent: InlinePresentationIntent) -> Bool {
    runs.contains { $0.inlinePresentationIntent?.contains(intent) == true }
  }

  fileprivate var checkboxes: [Bool] {
    runs.compactMap { run in
      [false, true].first { run.textual.attachment == AnyAttachment(TaskListCheckbox(isChecked: $0)) }
    }
  }
}

/// `MarkdownText` (320×240 pt) in a live `ImageRenderer`, which keeps running the view's `onChange`
/// and `task` work (parsing, Prism tokenizing, image loading) between snapshots.
///
/// `ImageRenderer` cannot draw UIKit-backed views such as the horizontal `ScrollView`
/// Textual wraps code blocks and tables in by default, so overflowing content wraps
/// here; the overflow mode only changes that container, not what is drawn inside it.
@MainActor
final class RenderedMarkdown {
  private let renderer: ImageRenderer<AnyView>

  init(_ markdown: String, colorScheme: ColorScheme = .light) {
    renderer = ImageRenderer(
      content: AnyView(
        MarkdownText(markdown)
          .textual.overflowMode(.wrap)
          .frame(width: 320, height: 240, alignment: .topLeading)
          .background(Color(uiColor: .systemBackground))
          .environment(\.colorScheme, colorScheme)))
    renderer.scale = 2
  }

  func snapshot() -> Snapshot {
    Snapshot(renderer.uiImage!)
  }

  /// The first snapshot satisfying `condition`, polled while SwiftUI keeps rendering.
  func waitUntil(
    timeout: Duration = .seconds(30), _ condition: (Snapshot) -> Bool
  ) async throws -> Snapshot {
    let deadline = ContinuousClock.now + timeout
    while true {
      let snapshot = snapshot()
      if condition(snapshot) { return snapshot }
      guard ContinuousClock.now < deadline else {
        Issue.record("Rendering did not reach the expected state within \(timeout)")
        throw RenderTimeout()
      }
      try await Task.sleep(for: .milliseconds(20))
    }
  }

  /// The first non-blank snapshot that stays identical over the next render pass.
  func settled() async throws -> Snapshot {
    var previous = try await waitUntil { !$0.isBlank }
    while true {
      let next = try await waitUntil { _ in true }
      if next == previous { return next }
      previous = next
    }
  }
}

struct RenderTimeout: Error {}

/// RGBA8 pixels of a snapshot, compared byte for byte.
struct Snapshot: Equatable {
  let width: Int
  let height: Int
  let pixels: [UInt8]

  init(_ image: UIImage) {
    let cgImage = image.cgImage!
    let width = cgImage.width
    let height = cgImage.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    pixels.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    self.width = width
    self.height = height
    self.pixels = pixels
  }

  /// The number of pixels whose RGB satisfies `predicate`.
  private func count(where predicate: (_ red: Int, _ green: Int, _ blue: Int) -> Bool) -> Int {
    pixels.withUnsafeBufferPointer { buffer in
      var count = 0
      for offset in stride(from: 0, to: buffer.count, by: 4)
      where predicate(Int(buffer[offset]), Int(buffer[offset + 1]), Int(buffer[offset + 2])) {
        count += 1
      }
      return count
    }
  }

  /// Every pixel has the background color of the top-left corner.
  var isBlank: Bool {
    let (red, green, blue) = (Int(pixels[0]), Int(pixels[1]), Int(pixels[2]))
    return pixelCount(red: red, green: green, blue: blue) == width * height
  }

  /// Pixels with a clearly saturated color, as syntax highlighting draws.
  var coloredPixelCount: Int {
    count { red, green, blue in max(red, green, blue) - min(red, green, blue) > 60 }
  }

  var meanLuminance: Double {
    let total = pixels.withUnsafeBufferPointer { buffer in
      var total = 0.0
      for offset in stride(from: 0, to: buffer.count, by: 4) {
        total += 0.2126 * Double(buffer[offset]) + 0.7152 * Double(buffer[offset + 1]) + 0.0722
          * Double(buffer[offset + 2])
      }
      return total
    }
    return total / Double(width * height) / 255
  }

  func pixelCount(red: Int, green: Int, blue: Int) -> Int {
    count { $0 == red && $1 == green && $2 == blue }
  }
}
