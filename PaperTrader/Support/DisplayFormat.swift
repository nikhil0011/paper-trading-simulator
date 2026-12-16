import Foundation
import Model

enum DisplayFormat {
    static let missingValue = "—"

    static func usd(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: Currency.usd.code))
    }

    static func signedUSD(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: Currency.usd.code).sign(strategy: .always()))
    }

    static func dateTime(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }

    static func zero(_ currency: Currency) -> String {
        Decimal.zero.formatted(.number.precision(.fractionLength(currency.decimalPlaces)))
    }

    static func btc(_ amount: Decimal) -> String {
        amount.formatted(.number.precision(.fractionLength(Currency.btc.decimalPlaces)))
    }
}
