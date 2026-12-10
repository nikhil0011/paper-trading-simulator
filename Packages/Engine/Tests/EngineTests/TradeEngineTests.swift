import Foundation
import Model
import Testing
@testable import Engine

private let received = ContinuousClock.now
private let engine = TradeEngine(stalePriceRule: StalePriceRule(time: FixedTime(now: received)))

private func price(_ text: String) -> PriceSnapshot {
    PriceSnapshot(price: decimal(text), receivedAt: received)
}

private func wallet(usd: String = "0", btc: String = "0") -> Wallet {
    Wallet(usd: decimal(usd), btc: decimal(btc))
}

struct BuyTests {
    @Test func buyingTakesTheDollarsAndCreditsBitcoinRoundedDown() throws {
        let after = try engine.buy(usd: 100, from: wallet(usd: "500", btc: "1"), at: price("60000"))

        #expect(after == wallet(usd: "400", btc: "1.00166666"))
    }

    @Test func theExactBalanceCanBeSpent() throws {
        let after = try engine.buy(usd: decimal("300.00"), from: wallet(usd: "300.00"), at: price("60000"))

        #expect(after == wallet(usd: "0", btc: "0.005"))
    }

    @Test func spendingOneCentMoreThanTheBalanceIsRejected() {
        #expect(throws: TradeError.insufficientUSD) {
            try engine.buy(usd: decimal("300.01"), from: wallet(usd: "300.00"), at: price("60000"))
        }
    }

    @Test(arguments: ["0", "-5", "0.001"])
    func anAmountThatIsNotPositiveIsRejected(amount: String) {
        #expect(throws: TradeError.amountNotPositive) {
            try engine.buy(usd: decimal(amount), from: wallet(usd: "300"), at: price("60000"))
        }
    }

    @Test func anAmountThatBuysNothingIsRejected() {
        #expect(throws: TradeError.amountTooSmall) {
            try engine.buy(usd: decimal("0.01"), from: wallet(usd: "300"), at: price("2000000"))
        }
    }
}

struct SellTests {
    @Test func sellingTakesTheBitcoinAndCreditsDollars() throws {
        let after = try engine.sell(btc: decimal("0.001"), from: wallet(usd: "5", btc: "0.003"), at: price("60000"))

        #expect(after == wallet(usd: "65", btc: "0.002"))
    }

    @Test(arguments: [("1234.564666", "1234.56"), ("1234.565", "1234.57")])
    func dollarsReceivedAreRoundedToTheNearestCent(market: String, credited: String) throws {
        let after = try engine.sell(btc: 1, from: wallet(btc: "1"), at: price(market))

        #expect(after == wallet(usd: credited))
    }

    @Test func sellingOneSatoshiMoreThanHeldIsRejected() {
        #expect(throws: TradeError.insufficientBTC) {
            try engine.sell(btc: decimal("0.00300001"), from: wallet(btc: "0.003"), at: price("60000"))
        }
    }

    @Test(arguments: ["0", "-1", "0.000000001"])
    func anAmountThatIsNotPositiveIsRejected(amount: String) {
        #expect(throws: TradeError.amountNotPositive) {
            try engine.sell(btc: decimal(amount), from: wallet(btc: "1"), at: price("60000"))
        }
    }

    @Test func anAmountThatEarnsNothingIsRejected() {
        #expect(throws: TradeError.amountTooSmall) {
            try engine.sell(btc: decimal("0.00000001"), from: wallet(btc: "1"), at: price("60000"))
        }
    }
}

struct TradePriceGuardTests {
    private let funded = wallet(usd: "300", btc: "1")

    @Test func tradingWithoutAPriceIsRejected() {
        #expect(throws: TradeError.noPrice) { try engine.buy(usd: 1, from: funded, at: nil) }
        #expect(throws: TradeError.noPrice) { try engine.sell(btc: 1, from: funded, at: nil) }
    }

    @Test(arguments: ["0", "-60000"])
    func aPriceThatIsNotPositiveIsRejected(market: String) {
        #expect(throws: TradeError.noPrice) { try engine.buy(usd: 1, from: funded, at: price(market)) }
        #expect(throws: TradeError.noPrice) { try engine.sell(btc: 1, from: funded, at: price(market)) }
    }

    @Test func tradingOnAStalePriceIsRejected() {
        let late = FixedTime(now: received.advanced(by: .seconds(6)))
        let lateEngine = TradeEngine(stalePriceRule: StalePriceRule(time: late))

        #expect(throws: TradeError.stalePrice) { try lateEngine.buy(usd: 1, from: funded, at: price("60000")) }
        #expect(throws: TradeError.stalePrice) { try lateEngine.sell(btc: 1, from: funded, at: price("60000")) }
    }
}

struct StartingWalletTests {
    @Test func aNewWalletHasTenThousandDollarsAndNoBitcoin() {
        #expect(Wallet.starting == wallet(usd: "10000"))
    }
}
