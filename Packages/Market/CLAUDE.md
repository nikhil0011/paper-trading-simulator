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
- A bad message is dropped and logged at debug level. It never reaches the engine and never crashes.
- Staleness uses the device receive time, not the exchange timestamp.
- Reconnect with exponential backoff and jitter, capped, with no fixed attempt limit. Resync candles over REST after every reconnect.
- Going to the background closes the socket and marks the price stale. Returning reconnects and reloads; trading waits for a new price, not for the candles.
- The candle merge is keyed by open time and gives the same result when run twice. REST replaces closed candles, and a finished candle is never reopened by a forming copy. The forming candle keeps the higher high, the lower low, the REST close (there is no receive time to say which is later) and the REST volume, never summed.
- Use `wss` with App Transport Security on. Never log payloads, balances or order details.
- `RESTClient` joins a load already in flight before doing anything else, with no `await` between the check and the store. It only knows its own loads, so the app creates one and shares it.
- `CandleLoader` keeps the last good candles in memory per symbol and interval, newest 500. A failed load reports the error and never clears them. Every address is built in `ExchangeEndpoints`, and every exchange spelling lives in Market.
- `SocketFeed.events()` gives states and messages in one stream, so `connected` is read before that socket's messages. The stream is unbounded. Cancelling the reader closes the socket.
- A socket belongs to one connection loop and is never stored on the actor: a shared one let an old loop close a new socket. `PriceSocket.close()` must be safe to call twice.
- The app sees the live market through `LiveMarket`. `MarketSession` runs the feeds; `CandleSync` loads and merges candles.
- `resume()` loads history over REST without waiting for a socket, and `connected` loads it again to close the gap.
- Trading needs a fresh price only, never candles. A lost price connection makes the price stale and resets the jump check, or a large move while away would reject every price.
- Choosing another interval replaces the candle socket and load; the `candles` stream stays, and each set says its interval so a late one can be dropped.
- `reload()` cuts the retry wait short, so "Try again" loads at once. A failed load with nothing saved publishes an empty set marked `loadFailed`.
- A new history load is queued behind the running one. Cancelling instead would let `RESTClient` join the new call to the older request.
- `candles` and `prices` have one long-lived reader each. An `AsyncStream` ends for good when its reader is cancelled, so a screen's `.task` must not read them directly.
- One `CandleLoader`, shared by the app: it owns the candle list for both REST and live. Raw candle messages are never dropped, or a closing candle is lost; only the published list is newest-only.
- If the live source is unreachable, fall back to a clearly labelled mock feed.
- Learn that a socket opened from its delegate, not from `sendPing`: a ping right after `resume` often gets no reply.

## Testing
- Tests first for validation, merge, backoff, stale-price and reconnect rules.
- Use a fake socket and an injected clock. Step time forward; never wait.
- Test reconnect, backoff and error mapping, not that fixed JSON decodes.
