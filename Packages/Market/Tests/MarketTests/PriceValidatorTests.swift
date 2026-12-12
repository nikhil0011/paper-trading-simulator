import Foundation
import Model
import Testing

@testable import Market

private func trade(
    event: String = "trade",
    symbol: String = "BTCUSDT",
    price: String = "\"47532.85000000\""
) -> Data {
    Data(
        "{\"e\":\"\(event)\",\"E\":1,\"s\":\"\(symbol)\",\"t\":2,\"p\":\(price),\"q\":\"0.1\"}".utf8
    )
}

private func decimal(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
}

private func rejection(
    of data: Data,
    in validator: inout PriceValidator
) -> PriceValidator.Rejection? {
    do {
        _ = try validator.price(from: data)
        return nil
    } catch {
        return error
    }
}

struct PriceValidatorTests {
    @Test func aTradeMessageGivesItsExactPrice() throws {
        var validator = PriceValidator()

        #expect(try validator.price(from: trade()) == decimal("47532.85"))
    }

    @Test func aMessageThatIsNotJSONIsRejectedAsStructure() {
        var validator = PriceValidator()

        #expect(rejection(of: Data("hello".utf8), in: &validator) == .structure)
    }

    @Test func aReplyWithoutAPriceIsRejectedAsStructure() {
        var validator = PriceValidator()
        let reply = Data("{\"result\":null,\"id\":1}".utf8)

        #expect(rejection(of: reply, in: &validator) == .structure)
    }

    @Test func aPriceSentAsANumberInsteadOfTextIsRejectedAsStructure() {
        var validator = PriceValidator()

        #expect(rejection(of: trade(price: "47532.85"), in: &validator) == .structure)
    }

    @Test func anEventThatIsNotATradeIsRejectedAsStructure() {
        var validator = PriceValidator()

        #expect(rejection(of: trade(event: "aggTrade"), in: &validator) == .structure)
    }

    @Test(arguments: ["\"abc\"", "\"1e5\"", "\"-5\"", "\"\"", "\"1,5\"", "\" 5\""])
    func aPriceThatIsNotPlainDigitsIsRejectedAsNumber(price: String) {
        var validator = PriceValidator()

        #expect(rejection(of: trade(price: price), in: &validator) == .number)
    }

    @Test(arguments: ["\"0\"", "\"0.00000000\""])
    func aPriceOfZeroIsRejectedAsSanity(price: String) {
        var validator = PriceValidator()

        #expect(rejection(of: trade(price: price), in: &validator) == .sanity)
    }

    @Test func aPriceForAnotherSymbolIsRejectedAsSanity() {
        var validator = PriceValidator()

        #expect(rejection(of: trade(symbol: "ETHUSDT"), in: &validator) == .sanity)
    }

    @Test func theFirstPriceIsAcceptedWithoutAJumpCheck() throws {
        var validator = PriceValidator()

        let tick = try validator.price(from: trade(price: "\"1.00\""))

        #expect(tick == 1)
    }

    @Test func aPriceThatJumpsMoreThanTheLimitIsRejectedAndTheLastGoodPriceStays() throws {
        var validator = PriceValidator()
        _ = try validator.price(from: trade(price: "\"50000\""))

        #expect(rejection(of: trade(price: "\"5000\""), in: &validator) == .jump)
        let next = try validator.price(from: trade(price: "\"50010\""))

        #expect(next == 50010)
    }

    @Test func aMoveOfExactlyTheLimitIsAccepted() throws {
        var validator = PriceValidator()
        _ = try validator.price(from: trade(price: "\"50000\""))

        let up = try validator.price(from: trade(price: "\"55000\""))
        let down = try validator.price(from: trade(price: "\"49500\""))

        #expect(up == 55000)
        #expect(down == 49500)
    }

    @Test func aMoveJustPastTheLimitIsRejectedInBothDirections() throws {
        var validator = PriceValidator()
        _ = try validator.price(from: trade(price: "\"50000\""))

        #expect(rejection(of: trade(price: "\"55000.01\""), in: &validator) == .jump)
        #expect(rejection(of: trade(price: "\"44999.99\""), in: &validator) == .jump)
    }

    @Test func aRejectedMessageDoesNotMoveTheJumpReference() throws {
        var validator = PriceValidator()
        _ = try validator.price(from: trade(price: "\"50000\""))
        _ = rejection(of: trade(symbol: "ETHUSDT", price: "\"3000\""), in: &validator)

        let next = try validator.price(from: trade(price: "\"50100\""))

        #expect(next == 50100)
    }
}
