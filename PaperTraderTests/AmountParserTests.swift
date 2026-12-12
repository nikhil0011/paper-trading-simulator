import Foundation
import Testing

@testable import PaperTrader

private let english = Locale(identifier: "en_US")
private let german = Locale(identifier: "de_DE")
private let indian = Locale(identifier: "en_IN")

struct AmountParserTests {
    @Test(arguments: [
        ("1234.56", english),
        ("1,234.56", english),
        ("1.234,56", german),
        ("1234,56", german),
        (" 1234.56 ", english),
    ])
    func theRegionDecidesWhatTheSeparatorsMean(text: String, locale: Locale) throws {
        let amount = try AmountParser.amount(from: text, decimalPlaces: 2, locale: locale)

        #expect(amount == Decimal(string: "1234.56"))
    }

    @Test func indianGroupingIsRead() throws {
        let amount = try AmountParser.amount(from: "1,00,000", decimalPlaces: 2, locale: indian)

        #expect(amount == 100_000)
    }

    @Test(arguments: [("5.", "5"), (".5", "0.5"), ("0.00000001", "0.00000001")])
    func anAmountStillBeingTypedIsRead(text: String, expected: String) throws {
        let amount = try AmountParser.amount(from: text, decimalPlaces: 8, locale: english)

        #expect(amount == Decimal(string: expected))
    }

    @Test(arguments: ["", "   "])
    func anEmptyFieldIsNoAmount(text: String) throws {
        let amount = try AmountParser.amount(from: text, decimalPlaces: 2, locale: english)

        #expect(amount == nil)
    }

    @Test(arguments: ["abc", "12abc", "-5", "1.2.3", ".", "1,5", "12,34.5", "1.000,5"])
    func textThatIsNotAnAmountIsRefused(text: String) {
        #expect(throws: AmountError.notANumber) {
            try AmountParser.amount(from: text, decimalPlaces: 2, locale: english)
        }
    }

    @Test func moreDecimalPlacesThanTheCurrencyHasAreRefused() {
        #expect(throws: AmountError.tooManyDecimalPlaces) {
            try AmountParser.amount(from: "1.234", decimalPlaces: 2, locale: english)
        }
    }
}
