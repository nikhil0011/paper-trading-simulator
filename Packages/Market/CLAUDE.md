# Market

REST candles and the live WebSocket price feed. It imports Model only.

## Owns
- One REST client: a timeout, a request log without payloads, typed errors (transport, server, decoding), 429 retry-after honoured, and one candle load per symbol and interval at a time.
- The WebSocket behind a protocol, owned by an actor, with a connection state enum: connecting, connected, reconnecting, failed.
- Price validation, stale-price tracking and the candle merge.

## Must not import
- UI or the database.

## Rules
- A price passes every layer before it reaches the engine: strict decode, parse as `Decimal`, sanity (above zero, expected symbol), jump check against the last accepted price, then freshness.
- Candles over REST are all or nothing: one bad row rejects the reply, so a gap is never silent. The last row is the forming candle, whatever the phone's clock says.
- A bad message is dropped and counted at debug level. It never reaches the engine and never crashes.
- Staleness uses the device receive time, not the exchange timestamp.
- Reconnect with exponential backoff and jitter, capped, with no fixed attempt limit. Resync candles over REST after every reconnect.
- Going to the background closes the socket and marks the price stale. Returning reconnects and resyncs before trading is enabled again.
- The candle merge is keyed by open time and gives the same result when run twice. REST replaces closed candles, and a finished candle is never reopened by a forming copy. The forming candle keeps the higher high, the lower low, the REST close (there is no receive time to say which is later) and the REST volume, never summed.
- Use `wss` with App Transport Security on. Never log payloads, balances or order details.
- `RESTClient` joins a load already in flight before doing anything else, with no `await` between the check and the store. It only knows its own loads, so the app creates one and shares it.
- `CandleLoader` keeps the last good candles in memory per symbol and interval, newest 500. A failed load reports the error and never clears them. Every address is built in `ExchangeEndpoints`, and every exchange spelling lives in Market.
- One `CandleLoader`, shared by the app: it owns the candle list for both REST and live. Raw candle messages are never dropped, or a closing candle is lost; only the published list is newest-only.
- If the live source is unreachable, fall back to a clearly labelled mock feed.

## Testing
- Tests first for validation, merge, backoff, stale-price and reconnect rules.
- Use a fake socket and an injected clock. Step time forward; never wait.
- Test reconnect, backoff and error mapping, not that fixed JSON decodes.
