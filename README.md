# Paper Trading Simulator

A native iOS app for practising BTC/USD trades with pretend money. It shows a live price and candle chart, buys and sells at that price, and keeps the balances and trade history on the device. You start with 10,000 USD.

Swift 6 with strict concurrency, SwiftUI, Swift Charts and SwiftData. iOS 17 or later.

## Demo

- [App demo](https://drive.google.com/file/d/1shIAKg3kdNTQaxUsi_-5e_DoM1QvnCu0/view?usp=sharing) (about 2 and a half minutes).
- [Code walkthrough](https://www.loom.com/share/03f91035c97442febe0d213fea6fb2cc)

## Screenshots

| Trade | Order | History | Empty history |
|---|---|---|---|
| ![Trade screen with live price and chart](docs/screenshots/01-trade.png) | ![Buy order with an amount entered](docs/screenshots/02-order.png) | ![History with a buy and a sell](docs/screenshots/03-history.png) | ![History with no trades](docs/screenshots/04-history-empty.png) |

## Build and run

You need Xcode 26.2 (the version CI uses) and a network connection. The price feed is a public exchange API, so there is no key to set up.

1. Clone the repository and open `PaperTrader.xcodeproj`.
2. Choose the `PaperTrader` scheme and an iPhone simulator, then press ⌘R.
3. To run on a real device, pick your own team under Signing & Capabilities.

Press ⌘U to run all tests. From the terminal:

```sh
xcodebuild test -project PaperTrader.xcodeproj -scheme PaperTrader \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

The project file is generated from `project.yml`. Run `xcodegen generate` only after editing that file.

## Architecture

Four local Swift packages and the app target. Dependencies point only downward.

```
App          SwiftUI views, view models, repositories
 ├─ Engine        trade rules, pure
 ├─ Persistence   SwiftData behind a protocol
 ├─ Market        REST candles, WebSocket price
 └─ Model         money, wallet and trade types (used by all three)
```

- **MVVM** screens. Each user event is an `Action`, and tests call actions.
- **Protocols at the edges:** network, socket, clock and database are injected, so tests use fakes.
- **One third-party package**, Factory, for dependency injection. Only the app target imports it.

## Decisions

**Money**
- Amounts are `Decimal`, never `Double` (charts are the one exception, for drawing).
- Rounding lives in one type. Dollars round to the nearest cent. Bitcoin bought rounds down, so the wallet never gets more than was paid for.
- Profit and loss uses one running average cost.

**Trading**
- An order fills at the latest live price at the moment of the tap, which can differ from the price on screen.
- A price received more than 5 seconds ago is refused. The age is measured with a monotonic clock, so changing the phone's time has no effect.
- A second tap is ignored while a trade is running, and each order has an ID that the engine refuses to repeat.
- A refused trade is saved in the history with its reason.

**Storage**
- One actor runs trades one at a time. Each trade is saved with a single `save`, so a failure leaves nothing behind.

**Market data**
- A price must decode, be positive, be for the expected symbol and be within 10% of the last one.
- The socket reconnects with exponential backoff and jitter, then the candles are loaded again to close the gap.
- When zoomed out, neighbouring candles are merged, so a price spike stays visible.

## Testing

Money, trade and market rules were written test first. View models and storage have tests written after the code. Views, gestures and the chart drawing have no automated tests.

## Known limits

- Prices and candles come from the BTC/USDT market. USDT, a token pegged to the dollar, is treated as USD.
- There is no mock price feed. If the exchange cannot be reached, trading is blocked.
- There is no button to reset the wallet, although the storage layer supports it.
- A 2-second wait after each trade is artificial, added so the loading state can be seen.
- A trade refused for an old price is recorded as "no price".
- When the price is old, it is marked, but the portfolio value is not.
- Text is ready for translation, but only English is provided.
- VoiceOver reads the latest price and the selected candle's values, but cannot step through candles.
- The wait for a socket to open has no timeout of its own.

## Next steps

- Combine the price stream and the candle stream into one connection. Two sockets were chosen for isolation and simpler code; the cost is two connections that can fail separately.
- Add the mock feed, clearly labelled, and a reset button.
- Measure launch time, memory and chart performance.
- Add translations and check a right-to-left layout.

## Engineering guardrails

Enable the local Git hooks once after cloning:

```sh
sh scripts/setup-hooks.sh
```

- **Commit message:** enforces `type(scope): subject`.
- **Before a commit:** blocks likely secrets.
- **Before a push:** tests the hooks and each package, and builds the app.

Hooks are local and can be skipped. The server-side backstops are GitHub secret scanning with push protection, and a CI workflow that builds and runs all tests on every push.
