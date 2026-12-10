import Foundation

public struct Wallet: Equatable, Sendable {
    public let usdBalance: Money
    public let btcBalance: Money

    /// Takes plain amounts so a balance cannot be built in the wrong currency.
    public init(usd: Decimal, btc: Decimal) {
        usdBalance = Money(usd, .usd)
        btcBalance = Money(btc, .btc)
    }

    public static let starting = Wallet(usd: 10_000, btc: 0)
}
