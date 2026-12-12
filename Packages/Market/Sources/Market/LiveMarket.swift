import Model

/// What the app needs from the live market.
public protocol LiveMarket: Sendable {
    /// The newest candle list, for one long-lived reader: cancelling it ends the stream for good.
    var candles: AsyncStream<CandleSet> { get }
    /// The newest price state, for one long-lived reader, like `candles`.
    var prices: AsyncStream<PriceState> { get }
    func resume() async
    func pause() async
    /// `nil` unless the price is fresh.
    func priceForTrade() async -> PriceSnapshot?
}
