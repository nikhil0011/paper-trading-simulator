# Model

Pure domain types. The bottom layer: it imports nothing else in this project.

## Owns
- `Money` and `Currency`. One generic `Money`; `Currency` is a struct with a code and decimal places, with `Currency.usd` (2) and `Currency.btc` (8) as constants.
- `Wallet` (`usdBalance` and `btcBalance`), its starting value and its total value at a price.
- `TradeOrder`, `TradeResult`, `TradeRecord`, `TradeStatus`, `TradeSide` and `TradeError`.
- `TimeProvider`, the monotonic time source that Engine and Market have injected.
- `StalePriceRule`, the one limit on price age, shared by Engine and Market.
- `makeLogger(category:)`, the one place the logging subsystem is named. A module makes its logger in the file that first logs, with its module's `LogCategory` case, added here when the module first logs.
- `Symbol`, `Candle` and `PriceSnapshot` (a price plus its device receive time).

## Must not import
- Anything else in this project.

## Rules
- Amounts are `Decimal`. Never `Double`.
- `Money` owns all rounding, using the places from its `Currency`. Nothing else rounds. The rounding mode is named explicitly.
- USD rounds to the nearest cent with plain rounding. BTC credited rounds down to 8 places, so the wallet never receives more than was paid for.
- Arithmetic between two different currencies is an error, never a silent mix.
- Keep `Money` thin: a struct around `Decimal`. Do not rebuild arithmetic that `Decimal` already does.
- All types are value types and `Sendable`.

## Testing
- Tests first. Test exactly at, and just above, each rounding boundary.
- Round-trip tests for any conversion to or from a stored or wire value.
