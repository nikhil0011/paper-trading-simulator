import Foundation
import Model
import Testing

@testable import Persistence

private let after = Wallet(usd: 9_900, btc: 1, averageCost: 100)

private func order(_ id: UUID = UUID(), side: TradeSide = .buy) -> TradeOrder {
    TradeOrder(id: id, side: side, amount: 100, price: 100, date: Date(timeIntervalSince1970: 0))
}

/// Stands in for the engine: Persistence must not import it.
private func fill(_ id: UUID, unlessIn completed: Set<UUID>) throws(TradeError) -> TradeResult {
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

/// Every store must pass the same tests. A new store is added here.
enum StoreKind: CaseIterable {
    case inMemory

    func makeStore() throws -> any WalletStore {
        switch self {
        case .inMemory: InMemoryWalletStore()
        }
    }
}

extension WalletStore {
    @discardableResult
    fileprivate func fillOrder(_ id: UUID) async throws -> TradeRecord {
        try await trade(order(id)) { _, completed throws(TradeError) in
            try fill(id, unlessIn: completed)
        }
    }

    @discardableResult
    fileprivate func refuseOrder(
        _ order: TradeOrder,
        because error: TradeError
    ) async throws -> TradeRecord {
        try await trade(order) { _, _ throws(TradeError) in
            throw error
        }
    }
}

struct WalletStoreContractTests {
    @Test(arguments: StoreKind.allCases) func aNewStoreHasTheStartingWalletAndNoHistory(
        kind: StoreKind
    ) async throws {
        let store = try kind.makeStore()
        #expect(try await store.wallet() == .starting)
        #expect(try await store.trades().isEmpty)
    }

    @Test(arguments: StoreKind.allCases) func aFilledTradeUpdatesTheWalletAndAddsARecord(
        kind: StoreKind
    ) async throws {
        let store = try kind.makeStore()
        let record = try await store.fillOrder(UUID())

        #expect(record.status == .filled)
        #expect(record.usdAmount == Money(100, .usd))
        #expect(try await store.wallet() == after)
        #expect(try await store.trades() == [record])
    }

    @Test(arguments: StoreKind.allCases, [TradeSide.buy, .sell])
    func aRefusedTradeIsRecordedAndChangesNoBalance(kind: StoreKind, side: TradeSide) async throws {
        let store = try kind.makeStore()
        let record = try await store.refuseOrder(order(side: side), because: .stalePrice)

        #expect(record.status == .refused(.stalePrice))
        #expect((record.usdAmount != nil) == (side == .buy))
        #expect((record.btcAmount != nil) == (side == .sell))
        #expect(try await store.wallet() == .starting)
        #expect(try await store.trades() == [record])
    }

    @Test(arguments: StoreKind.allCases) func aRepeatedOrderIsThrownAndNotRecorded(kind: StoreKind)
        async throws
    {
        let store = try kind.makeStore()
        let id = UUID()
        try await store.fillOrder(id)

        await #expect(throws: TradeError.duplicateTrade) {
            try await store.fillOrder(id)
        }
        #expect(try await store.trades().count == 1)
    }

    @Test(arguments: StoreKind.allCases)
    func aUsedIDIsRefusedEvenIfTheDecisionDoesNotCheck(kind: StoreKind) async throws {
        let store = try kind.makeStore()
        let id = UUID()
        try await store.fillOrder(id)

        await #expect(throws: TradeError.duplicateTrade) {
            try await store.trade(order(id)) { _, _ throws(TradeError) in
                try fill(id, unlessIn: [])
            }
        }
        #expect(try await store.trades().count == 1)
    }

    @Test(arguments: StoreKind.allCases)
    func aRepeatReportedByTheDecisionIsNotRecorded(kind: StoreKind) async throws {
        let store = try kind.makeStore()

        await #expect(throws: TradeError.duplicateTrade) {
            try await store.refuseOrder(order(), because: .duplicateTrade)
        }
        #expect(try await store.trades().isEmpty)
    }

    @Test(arguments: StoreKind.allCases) func theIDOfARefusedTradeCountsAsUsed(kind: StoreKind)
        async throws
    {
        let store = try kind.makeStore()
        let id = UUID()
        try await store.refuseOrder(order(id), because: .insufficientUSD)

        await #expect(throws: TradeError.duplicateTrade) {
            try await store.fillOrder(id)
        }
        #expect(try await store.wallet() == .starting)
    }

    @Test(arguments: StoreKind.allCases) func twoTapsAtTheSameMomentMakeOneTrade(kind: StoreKind)
        async throws
    {
        let store = try kind.makeStore()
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
        #expect(try await store.trades().count == 1)
    }

    @Test(arguments: StoreKind.allCases) func tradesAreNumberedInTheOrderTheyWereAnswered(
        kind: StoreKind
    ) async throws {
        let store = try kind.makeStore()
        try await store.fillOrder(UUID())
        try await store.refuseOrder(order(), because: .noPrice)
        try await store.fillOrder(UUID())

        #expect(try await store.trades().map(\.number) == [1, 2, 3])
    }

    @Test(arguments: StoreKind.allCases) func resetRestoresTheStartingWalletAndClearsTheHistory(
        kind: StoreKind
    ) async throws {
        let store = try kind.makeStore()
        try await store.fillOrder(UUID())

        try await store.reset()

        #expect(try await store.wallet() == .starting)
        #expect(try await store.trades().isEmpty)
    }
}
