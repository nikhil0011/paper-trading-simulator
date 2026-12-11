import Foundation

public struct TradeResult: Equatable, Sendable {
    public let id: UUID
    public let side: TradeSide
    public let btcAmount: Money
    public let usdAmount: Money
    public let price: Decimal
    public let wallet: Wallet
    /// Only a sell realises profit or loss; a buy has none.
    public let realisedProfit: Money?

    public init(
        id: UUID,
        side: TradeSide,
        btcAmount: Money,
        usdAmount: Money,
        price: Decimal,
        wallet: Wallet,
        realisedProfit: Money?
    ) {
        self.id = id
        self.side = side
        self.btcAmount = btcAmount
        self.usdAmount = usdAmount
        self.price = price
        self.wallet = wallet
        self.realisedProfit = realisedProfit
    }
}
