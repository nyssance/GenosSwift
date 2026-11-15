// SPDX-FileCopyrightText: 2018-2026 NY <nyssance@icloud.com>
// SPDX-License-Identifier: Apache-2.0

import SwiftUI
import Textual

/// Markdown rendering with syntax-highlighted code blocks, the `MarkdownText` of
/// Genos for Android: GFM (headings, emphasis, strikethrough, links, lists, task lists,
/// tables, block quotes, code blocks, images) on Textual's `StructuredText`, which
/// parses with Foundation's `AttributedString` Markdown parser and highlights code with
/// Prism. Light and dark appearances follow the environment.
///
/// Style with Textual's modifiers as needed, for example
/// `.textual.structuredTextStyle(.gitHub)` or `.textual.highlighterTheme(_:)`.
public struct MarkdownText: View {
  private let markdown: String

  public init(_ markdown: String) {
    self.markdown = markdown
  }

  public var body: some View {
    StructuredText(markdown, parser: GitHubFlavoredMarkdownParser())
  }
}

/// Textual's Markdown parser plus GFM task list items, which Foundation's parser keeps
/// as literal `[ ]` / `[x]` text: the marker opening the first paragraph of a list item
/// becomes a checkbox attachment, so copying the text still yields the Markdown marker.
@MainActor
struct GitHubFlavoredMarkdownParser: MarkupParser {
  private let markdown = AttributedStringMarkdownParser.markdown()

  func attributedString(for input: String) throws -> AttributedString {
    let parsed = try markdown.attributedString(for: input)
    var output = AttributedString()
    var cursor = parsed.startIndex
    var listItemsSeen = Set<Int>()
    var previousParagraph: Int?

    for run in parsed.runs {
      guard let components = run.presentationIntent?.components,
        components.count > 1,
        components[0].kind == .paragraph,
        components[0].identity != previousParagraph
      else {
        previousParagraph = run.presentationIntent?.components.first?.identity
        continue
      }
      previousParagraph = components[0].identity
      guard case .listItem = components[1].kind,
        listItemsSeen.insert(components[1].identity).inserted,
        let isChecked = Self.taskMarker(in: parsed.characters[run.range.lowerBound...])
      else { continue }

      let markerEnd = parsed.characters.index(run.range.lowerBound, offsetBy: 3)
      output.append(parsed[cursor..<run.range.lowerBound])
      var checkbox = AttributedString("\u{FFFC}", attributes: run.attributes)
      checkbox.textual.attachment = AnyAttachment(TaskListCheckbox(isChecked: isChecked))
      output.append(checkbox)
      cursor = markerEnd
    }
    output.append(parsed[cursor...])
    return output
  }

  /// `[ ]` or `[x]` / `[X]` followed by a space or tab, as GFM defines task list items.
  private static func taskMarker(in text: AttributedString.CharacterView.SubSequence) -> Bool? {
    let marker = String(text.prefix(4))
    guard marker.count == 4, marker.last == " " || marker.last == "\t" else { return nil }
    switch marker.prefix(3) {
    case "[ ]": return false
    case "[x]", "[X]": return true
    default: return nil
    }
  }
}

/// The checkbox of a GFM task list item, sized like a glyph of the surrounding text.
struct TaskListCheckbox: Attachment {
  let isChecked: Bool

  var description: String { isChecked ? "[x]" : "[ ]" }

  var selectionStyle: AttachmentSelectionStyle { .text }

  var body: some View {
    Image(systemName: isChecked ? "checkmark.square" : "square")
      .resizable()
      .aspectRatio(contentMode: .fit)
  }

  func baselineOffset(in environment: TextEnvironmentValues) -> CGFloat {
    FontScaled(CGFloat(-0.1)).resolve(in: environment)
  }

  func sizeThatFits(_: ProposedViewSize, in environment: TextEnvironmentValues) -> CGSize {
    FontScaled(CGSize(width: 1, height: 1)).resolve(in: environment)
  }
}
