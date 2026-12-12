import Foundation
import Model
import SwiftData
import Testing
import os

@testable import Persistence

private func decimal(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
}

private func order(_ id: UUID = UUID(), side: TradeSide = .buy) -> TradeOrder {
    TradeOrder(
        id: id,
        side: side,
        amount: decimal("0.12345678"),
        price: decimal("59999.99"),
        date: Date(timeIntervalSince1970: 1_796_919_240.123)
    )
}

// Values that a `Double` would change.
private let exact = Wallet(
    usd: decimal("20999999.97"),
    btc: decimal("12345678.12345678"),
    averageCost: decimal("100.00666666666666666666666666666666666667")
)

private func result(for id: UUID) -> TradeResult {
    TradeResult(
        id: id,
        side: .sell,
        btcAmount: Money(decimal("20999999.97690001"), .btc),
        usdAmount: Money(decimal("1234567890123.45"), .usd),
        price: decimal("59999.99000001"),
        wallet: exact,
        realisedProfit: Money(decimal("-15000.01"), .usd)
    )
}

private struct SaveFailed: Error {}

/// A store whose saves fail while `failing` is true.
private func storeThatCanFail(
    url: URL,
    failing: OSAllocatedUnfairLock<Bool>
) throws -> SwiftDataWalletStore {
    try SwiftDataWalletStore(url: url) { context in
        if failing.withLock({ $0 }) {
            throw SaveFailed()
        }
        try context.save()
    }
}

private func fill(
    _ store: SwiftDataWalletStore,
    _ id: UUID,
    leaving wallet: Wallet
) async throws -> TradeRecord {
    try await store.trade(order(id)) { _, _ throws(TradeError) in
        TradeResult(
            id: id,
            side: .buy,
            btcAmount: Money(1, .btc),
            usdAmount: Money(100, .usd),
            price: 100,
            wallet: wallet,
            realisedProfit: nil
        )
    }
}

struct SwiftDataWalletStoreTests {
    private let url = temporaryStoreURL()

    // These words are in users' databases.
    @Test func theSavedWordsDoNotChange() {
        let reasons = TradeError.allCases.map(\.rawValue)
        let sides = [TradeSide.buy.rawValue, TradeSide.sell.rawValue]

        #expect(
            reasons == [
                "amountNotPositive", "noPrice", "stalePrice", "insufficientUSD",
                "insufficientBTC", "amountTooSmall", "duplicateTrade",
            ]
        )
        #expect(sides == ["buy", "sell"])
    }

    @Test func aFilledTradeReadsBackExactlyAfterReopening() async throws {
        let id = UUID()
        let saved = try await open().trade(order(id, side: .sell)) { _, _ throws(TradeError) in
            result(for: id)
        }

        let reopened = try open()

        #expect(try await reopened.trades() == [saved])
        #expect(try await reopened.wallet() == exact)
    }

    @Test(arguments: TradeError.allCases.filter { $0 != .duplicateTrade })
    func everyRefusalReasonReadsBack(reason: TradeError) async throws {
        let saved = try await open().trade(order()) { _, _ throws(TradeError) in
            throw reason
        }

        #expect(try await open().trades() == [saved])
    }

    @Test func usedIDsAndNumbersCarryOnAfterReopening() async throws {
        let id = UUID()
        try await open().trade(order(id)) { _, _ throws(TradeError) in
            throw .stalePrice
        }

        let reopened = try open()

        await #expect(throws: TradeError.duplicateTrade) {
            try await reopened.trade(order(id)) { _, _ throws(TradeError) in
                result(for: id)
            }
        }
        let next = try await reopened.trade(order()) { _, _ throws(TradeError) in
            throw .noPrice
        }
        #expect(next.number == 2)
    }

    @Test func aResetSurvivesReopening() async throws {
        let id = UUID()
        let store = try open()
        try await store.trade(order(id)) { _, _ throws(TradeError) in
            result(for: id)
        }

        try await store.reset()
        let reopened = try open()

        #expect(try await reopened.wallet() == .starting)
        #expect(try await reopened.trades().isEmpty)
    }

    @Test(arguments: ["", "12abc", "1,5"])
    func anUnreadableAmountThrowsInsteadOfBeingGuessed(text: String) async throws {
        let store = try open()
        let context = ModelContext(try SwiftDataWalletStore.makeContainer(url: url))
        context.insert(WalletModel(usdBalance: text, btcBalance: "0", averageCost: "0"))
        try context.save()

        await #expect(throws: WalletStoreError.unreadable(text)) {
            try await store.wallet()
        }
    }

    @Test func aFailedSaveLeavesNothingAndDoesNotLeakIntoTheNextOne() async throws {
        let failing = OSAllocatedUnfairLock(initialState: false)
        let store = try storeThatCanFail(url: url, failing: failing)
        let afterFirst = Wallet(usd: 9_900, btc: 1, averageCost: 100)
        let first = try await fill(store, UUID(), leaving: afterFirst)

        failing.withLock { $0 = true }
        let id = UUID()
        await #expect(throws: SaveFailed.self) {
            try await fill(store, id, leaving: Wallet(usd: 1, btc: 99))
        }
        #expect(try await store.wallet() == afterFirst)
        #expect(try await store.trades() == [first])
        #expect(try await open().wallet() == afterFirst)
        #expect(try await open().trades() == [first])

        failing.withLock { $0 = false }
        let afterRetry = Wallet(usd: 9_800, btc: 2, averageCost: 100)
        let retried = try await fill(store, id, leaving: afterRetry)

        #expect(retried.number == 2)
        #expect(try await open().wallet() == afterRetry)
        #expect(try await open().trades() == [first, retried])
    }

    @Test func aFailedResetKeepsTheWalletAndTheHistory() async throws {
        let failing = OSAllocatedUnfairLock(initialState: false)
        let store = try storeThatCanFail(url: url, failing: failing)
        let wallet = Wallet(usd: 9_900, btc: 1, averageCost: 100)
        let saved = try await fill(store, UUID(), leaving: wallet)

        failing.withLock { $0 = true }
        await #expect(throws: SaveFailed.self) {
            try await store.reset()
        }

        #expect(try await open().wallet() == wallet)
        #expect(try await open().trades() == [saved])
    }
}

extension SwiftDataWalletStoreTests {
    private func open() throws -> SwiftDataWalletStore {
        try SwiftDataWalletStore(url: url)
    }
}
