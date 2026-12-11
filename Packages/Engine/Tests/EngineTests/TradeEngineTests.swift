import Foundation
import Model
import Testing

@testable import Engine

private let received = ContinuousClock.now
private let engine = TradeEngine(stalePriceRule: StalePriceRule(time: FixedTime(now: received)))

extension TradeEngine {
    fileprivate func buy(
        usd: Decimal,
        from wallet: Wallet,
        at snapshot: PriceSnapshot?
    ) throws(TradeError) -> TradeResult {
        try buy(id: UUID(), usd: usd, from: wallet, at: snapshot, completed: [])
    }

    fileprivate func sell(
        btc: Decimal,
        from wallet: Wallet,
        at snapshot: PriceSnapshot?
    ) throws(TradeError) -> TradeResult {
        try sell(id: UUID(), btc: btc, from: wallet, at: snapshot, completed: [])
    }
}

private func price(_ text: String) -> PriceSnapshot {
    PriceSnapshot(price: decimal(text), receivedAt: received)
}

private func wallet(usd: String = "0", btc: String = "0", averageCost: String = "0") -> Wallet {
    Wallet(usd: decimal(usd), btc: decimal(btc), averageCost: decimal(averageCost))
}

struct BuyTests {
    @Test func buyingTakesTheDollarsAndCreditsBitcoinRoundedDown() throws {
        let before = wallet(usd: "500", btc: "1", averageCost: "60000")
        let after = try engine.buy(usd: 100, from: before, at: price("60000"))
            .wallet

        #expect(after == wallet(usd: "400", btc: "1.00166666", averageCost: "60000"))
    }

    @Test func theExactBalanceCanBeSpent() throws {
        let funded = wallet(usd: "300.00")
        let after = try engine.buy(usd: decimal("300.00"), from: funded, at: price("60000")).wallet

        #expect(after == wallet(usd: "0", btc: "0.005", averageCost: "60000"))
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
        let before = wallet(usd: "5", btc: "0.003", averageCost: "50000")
        let after = try engine.sell(btc: decimal("0.001"), from: before, at: price("60000")).wallet

        #expect(after == wallet(usd: "65", btc: "0.002", averageCost: "50000"))
    }

    @Test(arguments: [("1234.564666", "1234.56"), ("1234.565", "1234.57")])
    func dollarsReceivedAreRoundedToTheNearestCent(market: String, credited: String) throws {
        let after = try engine.sell(btc: 1, from: wallet(btc: "1"), at: price(market)).wallet

        #expect(after == wallet(usd: credited))
    }

    @Test func sellingOneSatoshiMoreThanHeldIsRejected() {
        #expect(throws: TradeError.insufficientBTC) {
            try engine.sell(
                btc: decimal("0.00300001"),
                from: wallet(btc: "0.003"),
                at: price("60000")
            )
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
        #expect(throws: TradeError.noPrice) {
            try engine.buy(usd: 1, from: funded, at: nil)
        }

        #expect(throws: TradeError.noPrice) {
            try engine.sell(btc: 1, from: funded, at: nil)
        }
    }

    @Test(arguments: ["0", "-60000"])
    func aPriceThatIsNotPositiveIsRejected(market: String) {
        #expect(throws: TradeError.noPrice) {
            try engine.buy(usd: 1, from: funded, at: price(market))
        }
        #expect(throws: TradeError.noPrice) {
            try engine.sell(btc: 1, from: funded, at: price(market))
        }
    }

    @Test func tradingOnAStalePriceIsRejected() {
        let late = FixedTime(now: received.advanced(by: .seconds(6)))
        let lateEngine = TradeEngine(stalePriceRule: StalePriceRule(time: late))

        #expect(throws: TradeError.stalePrice) {
            try lateEngine.buy(usd: 1, from: funded, at: price("60000"))
        }
        #expect(throws: TradeError.stalePrice) {
            try lateEngine.sell(btc: 1, from: funded, at: price("60000"))
        }
    }
}

private func usd(_ text: String) -> Money {
    Money(decimal(text), .usd)
}

struct AverageCostTests {
    private let start = wallet(usd: "200000")

    private func twoBuys() throws -> Wallet {
        let first = try engine.buy(usd: 60_000, from: start, at: price("60000"))
            .wallet
        return try engine.buy(usd: 70_000, from: first, at: price("70000"))
            .wallet
    }

    @Test func eachBuyBlendsItsPriceIntoTheAverage() throws {
        #expect(
            try twoBuys()
                == wallet(usd: "70000", btc: "2", averageCost: "65000")
        )
    }

    @Test func aBuyRealisesNoProfit() throws {
        let result = try engine.buy(usd: 100, from: start, at: price("60000"))

        #expect(result.realisedProfit == nil)
    }

    @Test(arguments: [
        ("1", "80000", "15000"), ("0.5", "80000", "7500"),
        ("1", "50000", "-15000"),
    ])
    func aSellBooksProfitOrLossAgainstTheAverageAndKeepsIt(
        amount: String,
        market: String,
        profit: String
    ) throws {
        let result = try engine.sell(btc: decimal(amount), from: twoBuys(), at: price(market))

        #expect(result.realisedProfit == usd(profit))
        #expect(result.wallet.averageCost == 65_000)
    }

    @Test func sellingEverythingClearsTheAverage() throws {
        let result = try engine.sell(btc: 2, from: twoBuys(), at: price("80000"))

        #expect(result.wallet.averageCost == 0)
    }

    @Test func theAverageIsNotRoundedToCents() throws {
        let first = try engine.buy(usd: 100, from: start, at: price("100"))
            .wallet
        let second = try engine.buy(usd: decimal("200.02"), from: first, at: price("100.01")).wallet
        let result = try engine.sell(btc: 3, from: second, at: price("100.01"))

        #expect(result.realisedProfit == usd("0.01"))
    }
}

struct UnrealisedProfitTests {
    @Test(arguments: [("70000", "2500"), ("60000", "-2500"), ("65000", "0")])
    func itIsWhatSellingNowWouldMake(market: String, profit: String) {
        let held = wallet(btc: "0.5", averageCost: "65000")

        #expect(
            engine.unrealisedProfit(of: held, at: decimal(market))
                == usd(profit)
        )
    }

    @Test func withNoBitcoinThereIsNone() {
        #expect(engine.unrealisedProfit(of: .starting, at: 70_000) == usd("0"))
    }
}

struct DuplicateTradeTests {
    private let id = UUID()
    private let funded = wallet(usd: "100", btc: "1")

    private func buy(
        _ orderID: UUID,
        from wallet: Wallet,
        completed: Set<UUID>
    ) throws(TradeError) -> TradeResult {
        try engine.buy(
            id: orderID,
            usd: 100,
            from: wallet,
            at: price("60000"),
            completed: completed
        )
    }

    private func sell(_ orderID: UUID, completed: Set<UUID>) throws(TradeError) -> TradeResult {
        try engine.sell(id: orderID, btc: 1, from: funded, at: price("60000"), completed: completed)
    }

    @Test func theResultCarriesTheOrderID() throws {
        #expect(try buy(id, from: funded, completed: []).id == id)
        #expect(try sell(id, completed: []).id == id)
    }

    @Test func aDifferentOrderGoesThrough() throws {
        let result = try buy(UUID(), from: funded, completed: [id])

        #expect(result.wallet.usdBalance == usd("0"))
    }

    @Test func aRepeatedBuyIsRejected() {
        #expect(throws: TradeError.duplicateTrade) {
            try buy(id, from: funded, completed: [id])
        }
    }

    @Test func aRepeatedSellIsRejected() {
        #expect(throws: TradeError.duplicateTrade) {
            try sell(id, completed: [id])
        }
    }

    @Test func aRepeatIsReportedEvenWhenItCouldNoLongerBeAfforded() throws {
        let first = try buy(id, from: funded, completed: [])

        #expect(throws: TradeError.duplicateTrade) {
            try buy(id, from: first.wallet, completed: [first.id])
        }
    }
}

struct TradeDetailTests {
    @Test func aBuyReportsWhatWasTraded() throws {
        let funded = wallet(usd: "500")
        let result = try engine.buy(usd: 100, from: funded, at: price("60000"))

        #expect(result.side == .buy)
        #expect(result.usdAmount == usd("100"))
        #expect(result.btcAmount == Money(decimal("0.00166666"), .btc))
        #expect(result.price == 60_000)
    }

    @Test func aSellReportsWhatWasTraded() throws {
        let held = wallet(btc: "1")
        let result = try engine.sell(btc: decimal("0.5"), from: held, at: price("60000"))

        #expect(result.side == .sell)
        #expect(result.btcAmount == Money(decimal("0.5"), .btc))
        #expect(result.usdAmount == usd("30000"))
        #expect(result.price == 60_000)
    }
}

struct GuardOrderTests {
    private let lateEngine = TradeEngine(
        stalePriceRule: StalePriceRule(time: FixedTime(now: received.advanced(by: .seconds(6))))
    )

    @Test func aStalePriceIsReportedBeforeTooFewDollars() {
        #expect(throws: TradeError.stalePrice) {
            try lateEngine.buy(usd: 100, from: wallet(usd: "1"), at: price("60000"))
        }
    }

    @Test func aNonPositiveAmountIsReportedBeforeAMissingPrice() {
        #expect(throws: TradeError.amountNotPositive) {
            try engine.buy(usd: 0, from: wallet(usd: "100"), at: nil)
        }
        #expect(throws: TradeError.amountNotPositive) {
            try engine.sell(btc: 0, from: wallet(btc: "1"), at: nil)
        }
    }

    @Test func aStalePriceIsReportedBeforeTooLittleBitcoin() {
        #expect(throws: TradeError.stalePrice) {
            try lateEngine.sell(btc: 2, from: wallet(btc: "1"), at: price("60000"))
        }
    }

    @Test func aRepeatedIDIsReportedBeforeAnInvalidAmount() {
        let id = UUID()
        let funded = wallet(usd: "100", btc: "1")

        #expect(throws: TradeError.duplicateTrade) {
            try engine.buy(id: id, usd: 0, from: funded, at: price("60000"), completed: [id])
        }
        #expect(throws: TradeError.duplicateTrade) {
            try engine.sell(id: id, btc: 0, from: funded, at: price("60000"), completed: [id])
        }
    }
}

struct StartingWalletTests {
    @Test func aNewWalletHasTenThousandDollarsAndNoBitcoin() {
        #expect(Wallet.starting == wallet(usd: "10000"))
    }
}
