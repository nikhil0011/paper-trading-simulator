import Model

/// What the app needs from the live market.
public protocol LiveMarket: Sendable {
    /// The newest candle list, for one long-lived reader: cancelling it ends the stream for good.
    var candles: AsyncStream<CandleSet> { get }
    /// The newest price state, for one long-lived reader, like `candles`.
    var prices: AsyncStream<PriceState> { get }
    /// The state of the price connection, for one long-lived reader, like `candles`.
    var connections: AsyncStream<ConnectionState> { get }
    func select(_ interval: CandleInterval) async
    /// Loads the candle history again. Does nothing while paused.
    func reload() async
    func resume() async
    func pause() async
    /// `nil` unless the price is fresh.
    func priceForTrade() async -> PriceSnapshot?
}
