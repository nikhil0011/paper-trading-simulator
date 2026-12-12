import Foundation
import Model

enum DisplayFormat {
    static func usd(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: Currency.usd.code))
    }

    static func btc(_ amount: Decimal) -> String {
        amount.formatted(.number.precision(.fractionLength(Currency.btc.decimalPlaces)))
    }
}
