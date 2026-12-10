import Foundation

public struct PriceSnapshot: Equatable, Sendable {
    public let price: Decimal
    /// When the device received it, so a wrong exchange clock cannot make an old price look fresh.
    public let receivedAt: Date

    public init(price: Decimal, receivedAt: Date) {
        self.price = price
        self.receivedAt = receivedAt
    }
}
