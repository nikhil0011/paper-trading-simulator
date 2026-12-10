import Foundation

public enum MoneyError: Error, Equatable {
    case currencyMismatch(Currency, Currency)
}

/// An amount in one currency. The amount is always rounded to the currency's
/// decimal places, because the only way to create it rounds it.
/// All rounding in the app happens here.
public struct Money: Equatable, Sendable {
    public let amount: Decimal
    public let currency: Currency

    public init(_ amount: Decimal, _ currency: Currency) {
        self.amount = amount.rounded(
            currency.decimalPlaces,
            currency.roundingMode
        )
        self.currency = currency
    }

    public func adding(_ other: Money) throws(MoneyError) -> Money {
        try requireSameCurrency(as: other)
        return Money(amount + other.amount, currency)
    }

    public func subtracting(_ other: Money) throws(MoneyError) -> Money {
        try requireSameCurrency(as: other)
        return Money(
            amount - other.amount,
            currency
        )
    }

    public func multiplied(by factor: Decimal) -> Money {
        Money(amount * factor, currency)
    }

    private func requireSameCurrency(as other: Money) throws(MoneyError) {
        guard currency == other.currency else {
            throw .currencyMismatch(
                currency,
                other.currency
            )
        }
    }
}

// Private on purpose: only Money rounds.
extension Decimal {
    fileprivate func rounded(
        _ places: Int,
        _ mode: NSDecimalNumber.RoundingMode
    ) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, places, mode)
        return result
    }
}
