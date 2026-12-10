import Foundation

public struct PriceSnapshot: Equatable, Sendable {
    public let price: Decimal
    /// When the device received it, so no wrong clock can make an old price
    /// look fresh.
    public let receivedAt: ContinuousClock.Instant

    public init(price: Decimal, receivedAt: ContinuousClock.Instant) {
        self.price = price
        self.receivedAt = receivedAt
    }
}
