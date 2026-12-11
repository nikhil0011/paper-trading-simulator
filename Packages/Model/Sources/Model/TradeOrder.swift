import Foundation

public struct TradeOrder: Equatable, Sendable {
    public let id: UUID
    public let side: TradeSide
    /// Dollars for a buy, bitcoin for a sell.
    public let amount: Decimal
    /// The price on screen at the tap, if there was one.
    public let price: Decimal?
    public let date: Date

    public init(
        id: UUID,
        side: TradeSide,
        amount: Decimal,
        price: Decimal?,
        date: Date
    ) {
        self.id = id
        self.side = side
        self.amount = amount
        self.price = price
        self.date = date
    }
}
