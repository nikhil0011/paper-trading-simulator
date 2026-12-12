import Foundation

public struct Wallet: Equatable, Sendable {
    public static let starting = Wallet(usd: 10_000, btc: 0)
    public let usdBalance: Money
    public let btcBalance: Money
    /// Dollars paid per bitcoin still held. A ratio, not an amount, so it is
    /// not rounded to cents.
    public let averageCost: Decimal

    /// Takes plain amounts so a balance cannot be built in the wrong currency.
    public init(usd: Decimal, btc: Decimal, averageCost: Decimal = 0) {
        usdBalance = Money(usd, .usd)
        btcBalance = Money(btc, .btc)
        self.averageCost = btcBalance.amount > 0 ? averageCost : 0
    }

    public func totalValue(at price: Decimal) -> Money {
        Money(usdBalance.amount + btcBalance.amount * price, .usd)
    }
}
