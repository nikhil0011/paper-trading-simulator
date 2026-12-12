import Foundation
import Model

enum DisplayFormat {
    static func usd(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: Currency.usd.code))
    }

    static func zero(_ currency: Currency) -> String {
        Decimal.zero.formatted(.number.precision(.fractionLength(currency.decimalPlaces)))
    }

    static func btc(_ amount: Decimal) -> String {
        amount.formatted(.number.precision(.fractionLength(Currency.btc.decimalPlaces)))
    }
}
