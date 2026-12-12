# Paper Trading Simulator

Native Swift and SwiftUI paper trading simulator for BTC/USD. iOS 17+, Swift 6, strict concurrency.

## Commands
- Enable the Git hooks once per clone: `sh scripts/setup-hooks.sh`
- Test one package: `cd Packages/<Name> && swift test`
- Build the app: `xcodebuild build -project PaperTrader.xcodeproj -scheme PaperTrader -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO`
- Test everything through `TestPlan.xctestplan`, or press ⌘U (use any installed iPhone simulator): `xcodebuild test -project PaperTrader.xcodeproj -scheme PaperTrader -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO`
- A new test target must be added to `TestPlan.xctestplan` by hand, or ⌘U skips it silently.
- After editing `project.yml`: `xcodegen generate`
- Everything the pre-push hook runs: `bash .githooks/pre-push`

## Architecture
- MVVM screens, repositories for data, adapters around anything external.
- Four local packages. Dependencies point only downward: Model at the bottom, then Engine, Persistence and Market, then the app target.
- The app target holds views, view models and a Data folder of repositories that combine Market and Persistence.
- Each package and the app folder has its own `CLAUDE.md`: what it owns, what it must not import, how it is tested.

## Money
- Amounts are `Decimal`. `Double` only when handing values to Swift Charts.
- Rounding lives only in `Money`, with the rounding mode named explicitly.
- The balances are `usdBalance` and `btcBalance`. Do not call the BTC amount a "position".

## Rules
- Test first for Model, Engine and Market rules: write the failing test, see it fail, make it pass. Name tests as behaviours. Persistence and view models get tests after the code. UI, chart and polish are checked by running the app.
- Comment only the why, and only when needed. `///` only on public API another module uses. No commented-out code.
- Swift lines up to 100 characters. A call or declaration that fits stays on one line; otherwise one parameter per line.
- One `case` per line in an enum.
- `guard` and `do`/`catch` are always written over several lines, never `{ ... }` on one line.
- A `guard` with one condition ends `else {` on the same line. With two or more, each condition has its own line, and so does `else {` (swift-format enforces this).
- Type layout: stored properties first, no blank lines between them (internal `var`, internal `let`, `private(set) var`, `@Injected private var`, `private var`, `private let`), then private computed, `init`, nested types last. Extensions go below the body: internal members, one per conformance, private functions last. Private functions of a class, struct, actor or enum go in their own extension, last in the file, with `private` on each function. Views and view models keep their other methods in extensions too; services and small value types keep those in the body.
- Format with `xcrun swift-format format --in-place --recursive Packages PaperTrader PaperTraderTests`.
- Strict concurrency stays on. No detached tasks. No `@unchecked Sendable` without a comment saying why.
- Log with a `Logger` made by `makeLogger(category:)` from Model, with the module name as the category. Never `print`. Never log balances, order details or payloads.
- Throw typed errors. Never `fatalError`.
- Factory is the only third-party package, pinned to an exact version, and only the app target imports it. Do not add another package without asking. The four packages take dependencies through initializers, behind protocols.
- Secrets live in local uncommitted config, never in source.

## Commits
- Format `type(scope): subject`, subject up to 72 characters, imperative.
- Types: feat, fix, chore, test, docs, refactor. Scopes: model, engine, persistence, market, ui, app, repo, docs.
- No AI attribution: no Co-Authored-By trailer, no "Generated with" line, no session links.
- No third-party company names, code or internal details anywhere: not in source, paths, comments or links.
- The hooks in `.githooks` enforce this locally. They can be skipped, so do not rely on them.

## Working rules
- Every changed line traces to the request. No adjacent clean-up.
- If uncertain, ask. Present the interpretations instead of picking one silently.
- Match the existing style.
- Remove only what your own change orphans. Mention other dead code.
- A bug caused by a non-obvious pattern gets one line in the relevant module file.
