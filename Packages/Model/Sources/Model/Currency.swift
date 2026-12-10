import Foundation

public struct Currency: Hashable, Sendable {
    public let code: String
    public let decimalPlaces: Int
    public let roundingMode: NSDecimalNumber.RoundingMode

    public init(
        code: String,
        decimalPlaces: Int,
        roundingMode: NSDecimalNumber.RoundingMode
    ) {
        self.code = code
        self.decimalPlaces = decimalPlaces
        self.roundingMode = roundingMode
    }
}

extension Currency {
    public static let usd = Currency(
        code: "USD",
        decimalPlaces: 2,
        roundingMode: .plain
    )
    public static let btc = Currency(
        code: "BTC",
        decimalPlaces: 8,
        roundingMode: .down
    )
}
