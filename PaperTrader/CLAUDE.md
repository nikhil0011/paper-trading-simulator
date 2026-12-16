# App target

SwiftUI views, view models, navigation, and the Data folder (repositories that combine Market and Persistence). It wires the packages together. Nothing is off limits here.

## Rules
- One folder per feature, with `FeatureView.swift` and `FeatureViewModel.swift` together.
- A view owns its view model with `@State` and an explicit init. No logic in `body`.
- View models are `final class`, `@MainActor` on the whole class, and `@Observable`. Injected dependencies are marked `@ObservationIgnored`. Internal methods stay in the body, private ones go in an extension, enums at the bottom of the type.
- Property order: injected dependencies, observed state (`var`), `let`, private state.
- A screen's data state is one `ViewState` enum (loading, success, empty, error). No loose `isLoading` booleans.
- A screen with a `ViewState` draws it with `ScreenContainer`, which also gives it pull to refresh.
- Every user event is an `Action` enum handled by one `onAction(_:) async`. Tests call actions.
- Sheets and alerts are optional enum properties on the view model.
- Intervals, order sides and error reasons are enums, and user-facing text lives on the enum.
- Dependencies are registered in one Factory `Container` extension and read with `@Injected`, marked `@ObservationIgnored` in `@Observable` classes. Services are typed as protocols. Shared objects, such as the price feed and the database owner, use the `.singleton` scope.
- A load started by the screen uses `.task(id:)`. A view-model load keeps a task handle, cancels the previous one, and checks for cancellation after each `await`.
- Every screen supports pull to refresh with `.refreshable`. It reloads REST data only; the live price already arrives by itself.
- The UI reads the live price at most every 250 ms. Buy and Sell read the freshest price from Market directly.
- Colours come from the roles in `Theme/Colors.xcassets` and gaps from `Spacing`. No hex values or raw spacing numbers in views.
- Text uses the fonts in `Theme/Typography.swift` and a String Catalog, with no hardcoded user-facing text. Use leading and trailing. Use one shared number and date formatter.
- New text is a manual key in `Localizable.xcstrings`, named with its feature first (`tradeBuy`), and read through its generated symbol: `Text(.tradeBuy)`.
- Up and down use an arrow or a sign as well as colour. Every control has an accessibility label, and a disabled Buy or Sell says why.
- `CandleChart` takes `window` by value, with a binding for the scroll position only. Read through a binding, it can be newer than `candles` for one render, which hangs the app on an interval switch.
- A market stream has one reader. Screens subscribe through `MarketRepository`, which never cancels its own.

## Testing
- Every test suite that touches the container carries `@Suite(.container)`. Without it, parallel tests leak overrides into each other (measured: 39 of 40 cases).
- View models get tests after the code: call `onAction` and assert the state, including loading then loaded and the error path. These tests are `@MainActor`.
- UI, the chart and polish are checked by running the app.
