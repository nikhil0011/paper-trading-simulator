import Foundation
import Model
import Testing

@testable import Persistence

private let after = Wallet(usd: 9_900, btc: 1, averageCost: 100)

private func order(_ id: UUID = UUID(), side: TradeSide = .buy) -> TradeOrder {
    TradeOrder(
        id: id,
        side: side,
        amount: 100,
        price: 100,
        date: Date(timeIntervalSince1970: 0)
    )
}

/// Stands in for the engine: Persistence must not import it.
private func fill(
    _ id: UUID,
    unlessIn completed: Set<UUID>
) throws(TradeError) -> TradeResult {
    guard !completed.contains(id) else {
        throw .duplicateTrade
    }
    return TradeResult(
        id: id,
        side: .buy,
        btcAmount: Money(1, .btc),
        usdAmount: Money(100, .usd),
        price: 100,
        wallet: after,
        realisedProfit: nil
    )
}

extension InMemoryWalletStore {
    @discardableResult
    fileprivate func fillOrder(_ id: UUID) throws -> TradeRecord {
        try trade(order(id)) { _, completed throws(TradeError) in
            try fill(id, unlessIn: completed)
        }
    }

    @discardableResult
    fileprivate func refuseOrder(
        _ order: TradeOrder,
        because error: TradeError
    ) throws -> TradeRecord {
        try trade(order) { _, _ throws(TradeError) in
            throw error
        }
    }
}

struct InMemoryWalletStoreTests {
    private let store = InMemoryWalletStore()

    @Test func aNewStoreHasTheStartingWalletAndNoHistory() async {
        #expect(await store.wallet() == .starting)
        #expect(await store.trades().isEmpty)
    }

    @Test func aFilledTradeUpdatesTheWalletAndAddsARecord() async throws {
        let record = try await store.fillOrder(UUID())

        #expect(record.status == .filled)
        #expect(record.usdAmount == Money(100, .usd))
        #expect(await store.wallet() == after)
        #expect(await store.trades() == [record])
    }

    @Test(arguments: [TradeSide.buy, .sell])
    func aRefusedTradeIsRecordedAndChangesNoBalance(
        side: TradeSide
    ) async throws {
        let record = try await store.refuseOrder(
            order(side: side),
            because: .stalePrice
        )

        #expect(record.status == .refused(.stalePrice))
        #expect((record.usdAmount != nil) == (side == .buy))
        #expect((record.btcAmount != nil) == (side == .sell))
        #expect(await store.wallet() == .starting)
        #expect(await store.trades() == [record])
    }

    @Test func aRepeatedOrderIsThrownAndNotRecorded() async throws {
        let id = UUID()
        try await store.fillOrder(id)

        await #expect(throws: TradeError.duplicateTrade) {
            try await store.fillOrder(id)
        }
        #expect(await store.trades().count == 1)
    }

    @Test func theIDOfARefusedTradeCountsAsUsed() async throws {
        let id = UUID()
        try await store.refuseOrder(order(id), because: .insufficientUSD)

        await #expect(throws: TradeError.duplicateTrade) {
            try await store.fillOrder(id)
        }
        #expect(await store.wallet() == .starting)
    }

    @Test func twoTapsAtTheSameMomentMakeOneTrade() async {
        let id = UUID()

        let fills = await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<50 {
                group.addTask {
                    (try? await store.fillOrder(id)) != nil
                }
            }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }

        #expect(fills == 1)
        #expect(await store.trades().count == 1)
    }

    @Test func tradesAreNumberedInTheOrderTheyWereAnswered() async throws {
        try await store.fillOrder(UUID())
        try await store.refuseOrder(order(), because: .noPrice)
        try await store.fillOrder(UUID())

        #expect(await store.trades().map(\.number) == [1, 2, 3])
    }

    @Test func resetRestoresTheStartingWalletAndClearsTheHistory() async throws
    {
        try await store.fillOrder(UUID())

        await store.reset()

        #expect(await store.wallet() == .starting)
        #expect(await store.trades().isEmpty)
    }
}
