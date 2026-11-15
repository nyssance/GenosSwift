# Changelog

All notable changes to Genos for iOS are documented in this file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [3.0.0-alpha04] - 2026-11-16

### Added

- Tests: `NavigateAction` pushes onto its own tab, `push` onto the selected one.
- Tests: `MarkdownText` renders every GFM feature (headings, emphasis, strikethrough,
  links, inline code, lists, task lists, tables, block quotes, code blocks, syntax
  highlighting, images, light and dark), each checked on the parsed structure and on
  rendered pixels against a plain paragraph of the same text.

### Changed

- **Breaking:** Swift tools 6.4 — building Genos requires Xcode 27. The deployment
  target stays iOS 26. Warnings are errors for Genos's own targets (SwiftPM ignores
  warning control for remote dependencies, so applications are unaffected).
- **Breaking:** `\.navigate` is a `NavigateAction` value instead of a closure, so
  SwiftUI can compare it and views reading it are no longer invalidated on every
  update (the Xcode 27 `@Entry` closure diagnostic). Call sites (`navigate(key)`)
  are unchanged.
- **Breaking:** approachable concurrency (`NonisolatedNonsendingByDefault`,
  `InferIsolatedConformances`). `Http` requests and JSON decoding are `@concurrent`,
  explicitly off the caller's actor, so `Http.get`/`post`/`put`/`delete` decode into
  `T: Decodable & Sendable`; request bodies no longer need to be `Sendable`.
- **Breaking:** `MarkdownText` renders on [Textual](https://github.com/gonzalezreal/textual)
  0.5.0 instead of MarkdownUI + Highlightr. MarkdownUI is in maintenance mode (its
  successor is Textual) and its `dlsym` lookup of cmark symbols is reported to fail App
  Store automated review; Highlightr is no longer maintained. `MarkdownText(_:)` is
  unchanged. `CodeHighlighter` is removed; style with Textual's modifiers instead
  (`.textual.structuredTextStyle(_:)`, `.textual.highlighterTheme(_:)`), and import
  Textual rather than MarkdownUI to do so. Code blocks and wide tables scroll
  horizontally (`.textual.overflowMode(.wrap)` wraps them), and the highlighter theme
  follows light and dark appearance by itself. Task list items still render as
  checkboxes: Foundation's Markdown parser keeps `[ ]` / `[x]` as text, so Genos
  converts them through Textual's `MarkupParser`.
- CI runs on Xcode 27.

## [3.0.0-alpha03] - 2026-07-30

### Fixed

- **Critical:** launch crash on device Release builds. The compiler statically
  initializes `Synchronization.Mutex` globals at compile time, and on device
  builds this zeroed out the guarded state's member defaults — `Global.authHeader`
  became an empty string, crashing CFNetwork inside
  `URLRequest.setValue(_:forHTTPHeaderField:)` on the first authenticated request
  (`listStartPage`/`listPageSize` were likewise zeroed). `Global` and `Router`
  storage now sits behind `OSAllocatedUnfairLock`, whose heap-allocated state
  cannot be constant-folded. Simulator builds were unaffected, which is why CI
  did not catch it.

## [3.0.0-alpha02] - 2026-07-30

### Added

- `Http`: `session:` injection (URLProtocol-testable) and an instance-level
  `onUnauthorized: (@Sendable () async -> Bool)?` refresh policy — return `true` after
  refreshing to retry the request once with the fresh `Global.authToken`. When the policy
  is set, 401 no longer fires `Global.onUnauthorized`.
- `HttpError` conforms to `LocalizedError` (status + truncated body); new
  `InvalidPathError` for paths that cannot form a URL.
- `GenosTab`: explicit `id:` parameter so duplicate titles stay `Identifiable`-safe.
- `UiState: Sendable` when `T: Sendable`.
- Package localization (`defaultLocalization: en`, String Catalog with zh-Hans) for the
  built-in "Load failed" / "Retry" strings.
- `Router.resolve` passes query parameters through to `create` (path parameters win on
  name collisions).
- Tests: `Http` (auth header, 401 retry policy, error mapping, body encoding), `Pager`
  stale-load, `Router` query parameters.

### Changed

- **Breaking:** `Global.onUnauthorized` and `Router.route` create closures are
  `@Sendable` (no-capture literals are unaffected).
- **Breaking:** `Http.post`/`put` explicit with/without-body overloads replace the
  `body: (some Encodable)? = nil as Int?` default-generic trick; a non-nil `Optional`
  body now encodes as its wrapped value would, and bodyless calls take the dedicated
  overload.

### Fixed

- `Global` and `Router` mutable statics are `Mutex`-guarded — the
  `nonisolated(unsafe)` data race between MainActor writers and background readers
  (e.g. `Http.send` reading `authToken`) is gone.
- `Http` no longer force-unwraps URL construction or the `HTTPURLResponse` cast.
- Cold-start deep links are buffered until navigation restore completes instead of
  being clobbered by it.
- `Pager`: results from a superseded generation (`refresh()` during an in-flight
  `loadMore()`) are discarded.

## [3.0.0-alpha01] - 2026-07-24

### Added

- Genos 3: full rewrite on the official 2026 iOS stack, sharing the Genos 3 for Android
  vocabulary — SwiftUI, `NavigationStack(path:)` with application-owned `NavKey` values
  (one path per tab in `GenosApp`), `Router` deep links, `navigate` environment action,
  `ListView` / `DetailView` with `Pager` / `Loader`, `Http` on URLSession async/await +
  Codable with `Global.onUnauthorized` on 401, `MarkdownText`, `@Observable` state.
- `MarkdownText`: full GFM with syntax-highlighted code blocks (MarkdownUI +
  Highlightr, the pair Genos for Android exports); `CodeHighlighter` is public for
  applications bringing their own markdown theme.
- Navigation state restoration: the selected tab and every path survive process death
  (SceneStorage), the `rememberNavBackStack` guarantee of Android.
- Samples: `catalog` (list / detail / markdown / zoom transition / deep links) and
  replicas of real products — `airbnb`, `instagram`, `tiktok`.
- CI: build, tests and swift-format lint on every push and pull request.

### Removed

- **Breaking:** the entire UIKit implementation (0.2.x) and CocoaPods distribution —
  Genos 3 is a Swift Package, iOS 26+.
