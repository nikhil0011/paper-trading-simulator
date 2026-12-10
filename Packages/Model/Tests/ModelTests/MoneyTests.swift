import Foundation
import Testing

@testable import Model

/// Decimals are built from strings: a literal such as 1234.565 goes through
/// Double.
private func decimal(_ text: String) -> Decimal {
    Decimal(string: text)!
}

private func usd(_ text: String) -> Money { Money(decimal(text), .usd) }
private func btc(_ text: String) -> Money { Money(decimal(text), .btc) }

struct MoneyRoundingTests {
    @Test(arguments: [
        ("1234.565", "1234.57"),  // exactly half a cent goes up
        ("1234.564666", "1234.56"),  // below half goes down
        ("0.005", "0.01"),
        ("-1.005", "-1.01"),  // a loss rounds the same way, away from zero
        ("100.10", "100.1"),
    ])
    func usdRoundsToTheNearestCent(input: String, expected: String) {
        #expect(usd(input).amount == decimal(expected))
    }

    @Test(arguments: [
        ("0.00166666664", "0.00166666"),
        // a 9 in the ninth place still goes down
        ("0.123456789", "0.12345678"),
        ("0.000000009", "0"),  // less than one satoshi is nothing
        ("0.00000001", "0.00000001"),
        ("20999999.97690001", "20999999.97690001"),
    ])
    func btcAlwaysRoundsDownToEightPlaces(input: String, expected: String) {
        #expect(btc(input).amount == decimal(expected))
    }
}

struct MoneyArithmeticTests {
    @Test func addingTheSameCurrencySumsTheAmounts() throws {
        #expect(try btc("0.7").adding(btc("0.1")) == btc("0.8"))
    }

    @Test func subtractingMoreThanThereIsGivesANegativeAmount() throws {
        #expect(try usd("1.00").subtracting(usd("2.50")) == usd("-1.50"))
    }

    @Test func addingDifferentCurrenciesIsRejected() {
        #expect(throws: MoneyError.currencyMismatch(.usd, .btc)) {
            try usd("1").adding(btc("1"))
        }
    }

    @Test func subtractingDifferentCurrenciesIsRejected() {
        #expect(throws: MoneyError.currencyMismatch(.btc, .usd)) {
            try btc("1").subtracting(usd("1"))
        }
    }

    @Test func multiplyingRoundsByTheCurrencyRule() {
        #expect(usd("10.00").multiplied(by: decimal("0.3335")) == usd("3.34"))
        #expect(
            btc("0.00000003").multiplied(by: decimal("0.5"))
                == btc("0.00000001")
        )
    }

    @Test func theSameNumberInTwoCurrenciesIsNotEqual() {
        #expect(usd("1") != btc("1"))
    }
}
