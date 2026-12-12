# Engine

Pure module that decides every trade, so balances stay right even when the UI or the feed misbehaves.

## Owns
- Buy and sell rules, wallet math over `usdBalance` and `btcBalance`, and the trade guards.
- Average-cost profit and loss: one running average cost for the BTC balance. A buy blends the new price in; a sell leaves the average unchanged and books the profit against it.
- Trade IDs (idempotency) and reset. The stale-price rule lives in Model, shared with Market.

## Must not import
- UI, networking or the database. It imports Model only.

## Rules
- Guards run before any change: positive quantity, enough balance, enough BTC to sell, price present and not stale, symbol known. Each returns a typed error, never a string.
- A market order fills at the latest live price at the moment of the tap. No spread, no slippage, no shorting, no leverage.
- Time comes from the injected `TimeProvider` (a monotonic `ContinuousClock.Instant`). The engine never reads a clock itself.
- Market hands the engine a `PriceSnapshot`. The engine enforces staleness itself, as well as the view.
- A trade has an ID, so a double tap cannot create two trades.
- Reset zeroes `btcBalance` and clears the history.

## Testing
- Tests first. The engine gets the most cases, because money bugs cost the most.
- Cases: exact balance, insufficient balance, selling more than held, zero and negative quantity, rounding at each boundary, stale price, duplicate trade ID, reset.
- Fake the clock. Never wait for time, except in the one test that proves the real `ContinuousTimeProvider` is wired.
