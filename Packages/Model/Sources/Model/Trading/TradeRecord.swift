import Foundation

public enum TradeStatus: Equatable, Sendable {
    case filled
    case refused(TradeError)
}

public struct TradeRecord: Equatable, Sendable {
    public let id: UUID
    /// Orders the history without relying on the phone's clock.
    public let number: Int
    public let side: TradeSide
    public let status: TradeStatus
    /// A refused trade knows only the amount that was asked for.
    public let btcAmount: Money?
    public let usdAmount: Money?
    public let price: Decimal?
    public let realisedProfit: Money?
    public let executedAt: Date

    public init(
        id: UUID,
        number: Int,
        side: TradeSide,
        status: TradeStatus,
        btcAmount: Money?,
        usdAmount: Money?,
        price: Decimal?,
        realisedProfit: Money?,
        executedAt: Date
    ) {
        self.id = id
        self.number = number
        self.side = side
        self.status = status
        self.btcAmount = btcAmount
        self.usdAmount = usdAmount
        self.price = price
        self.realisedProfit = realisedProfit
        self.executedAt = executedAt
    }
}
