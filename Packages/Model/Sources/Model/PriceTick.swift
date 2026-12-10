import Foundation

/// A price update from the exchange, not a user's buy or sell.
public struct PriceTick: Equatable, Sendable {
    public let symbol: Symbol
    public let price: Decimal
    /// When the device received it, not the exchange's timestamp.
    public let receivedAt: ContinuousClock.Instant

    public init(
        symbol: Symbol,
        price: Decimal,
        receivedAt: ContinuousClock.Instant
    ) {
        self.symbol = symbol
        self.price = price
        self.receivedAt = receivedAt
    }
}
