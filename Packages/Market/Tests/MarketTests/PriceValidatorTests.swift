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
) -> PriceValidator.PriceRejection? {
    do {
        _ = try validator.validate(data, receivedAt: .now)
        return nil
    } catch {
        return error
    }
}

struct PriceValidatorTests {
    @Test func aTradeMessageBecomesATickWithAnExactPrice() throws {
        var validator = PriceValidator()
        let received = ContinuousClock.now

        let tick = try validator.validate(trade(), receivedAt: received)

        #expect(
            tick == PriceTick(symbol: .btcUSD, price: decimal("47532.85"), receivedAt: received)
        )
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

        let tick = try validator.validate(trade(price: "\"1.00\""), receivedAt: .now)

        #expect(tick.price == 1)
    }

    @Test func aPriceThatJumpsMoreThanTheLimitIsRejectedAndTheLastGoodPriceStays() throws {
        var validator = PriceValidator()
        _ = try validator.validate(trade(price: "\"50000\""), receivedAt: .now)

        #expect(rejection(of: trade(price: "\"5000\""), in: &validator) == .jump)
        let next = try validator.validate(trade(price: "\"50010\""), receivedAt: .now)

        #expect(next.price == 50010)
    }

    @Test func aMoveOfExactlyTheLimitIsAccepted() throws {
        var validator = PriceValidator()
        _ = try validator.validate(trade(price: "\"50000\""), receivedAt: .now)

        let up = try validator.validate(trade(price: "\"55000\""), receivedAt: .now)
        let down = try validator.validate(trade(price: "\"49500\""), receivedAt: .now)

        #expect(up.price == 55000)
        #expect(down.price == 49500)
    }

    @Test func aMoveJustPastTheLimitIsRejectedInBothDirections() throws {
        var validator = PriceValidator()
        _ = try validator.validate(trade(price: "\"50000\""), receivedAt: .now)

        #expect(rejection(of: trade(price: "\"55000.01\""), in: &validator) == .jump)
        #expect(rejection(of: trade(price: "\"44999.99\""), in: &validator) == .jump)
    }

    @Test func aRejectedMessageDoesNotMoveTheJumpReference() throws {
        var validator = PriceValidator()
        _ = try validator.validate(trade(price: "\"50000\""), receivedAt: .now)
        _ = rejection(of: trade(symbol: "ETHUSDT", price: "\"3000\""), in: &validator)

        let next = try validator.validate(trade(price: "\"50100\""), receivedAt: .now)

        #expect(next.price == 50100)
    }
}
