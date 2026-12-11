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
        date: Date(timeIntervalSince1970: 1_000)
    )
}

/// Stands in for the engine: Persistence must not import it.
private func fill(_ id: UUID) -> TradeResult {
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

/// Refuses from the wallet it is handed, so a store that hands over an old one overspends.
private func spend(
    _ usd: Decimal,
    id: UUID,
    from wallet: Wallet
) throws(TradeError) -> TradeResult {
    guard usd <= wallet.usdBalance.amount else {
        throw .insufficientUSD
    }
    return TradeResult(
        id: id,
        side: .buy,
        btcAmount: Money(1, .btc),
        usdAmount: Money(usd, .usd),
        price: 100,
        wallet: Wallet(usd: wallet.usdBalance.amount - usd, btc: wallet.btcBalance.amount + 1),
        realisedProfit: nil
    )
}

/// A fresh database file for each test, so tests cannot see each other's rows.
func temporaryStoreURL() -> URL {
    URL.temporaryDirectory.appending(path: "WalletStoreTests-\(UUID().uuidString).store")
}

/// Every store must pass the same tests. A new store is added here.
enum StoreKind: CaseIterable {
    case inMemory
    case swiftData

    func makeStore(wallet: Wallet = .starting) throws -> any WalletStore {
        switch self {
        case .inMemory:
            return InMemoryWalletStore(wallet: wallet)
        case .swiftData:
            return try SwiftDataWalletStore(url: temporaryStoreURL(), startingWallet: wallet)
        }
    }
}

extension WalletStore {
    @discardableResult
    fileprivate func fillOrder(_ id: UUID) async throws -> TradeRecord {
        try await trade(order(id)) { _, _ throws(TradeError) in
            fill(id)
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
        let asked = order(side: side)

        let record = try await store.refuseOrder(asked, because: .stalePrice)

        let expected = TradeRecord(
            id: asked.id,
            number: 1,
            side: side,
            status: .refused(.stalePrice),
            btcAmount: side == .sell ? Money(100, .btc) : nil,
            usdAmount: side == .buy ? Money(100, .usd) : nil,
            price: 100,
            realisedProfit: nil,
            executedAt: asked.date
        )
        #expect(record == expected)
        #expect(try await store.wallet() == .starting)
        #expect(try await store.trades() == [expected])
    }

    @Test(arguments: StoreKind.allCases)
    func aFilledSellIsRecordedWithEveryDetail(kind: StoreKind) async throws {
        let store = try kind.makeStore()
        let asked = order(side: .sell)
        let result = TradeResult(
            id: asked.id,
            side: .sell,
            btcAmount: Money(2, .btc),
            usdAmount: Money(300, .usd),
            price: 150,
            wallet: after,
            realisedProfit: Money(50, .usd)
        )

        try await store.trade(asked) { _, _ throws(TradeError) in
            result
        }

        let expected = TradeRecord(
            id: asked.id,
            number: 1,
            side: .sell,
            status: .filled,
            btcAmount: Money(2, .btc),
            usdAmount: Money(300, .usd),
            price: 150,
            realisedProfit: Money(50, .usd),
            executedAt: asked.date
        )
        #expect(try await store.trades() == [expected])
    }

    @Test(arguments: StoreKind.allCases)
    func theDecisionIsGivenTheCurrentWalletAndEveryUsedID(kind: StoreKind) async throws {
        let store = try kind.makeStore()
        let filled = UUID()
        let refused = UUID()
        try await store.fillOrder(filled)
        try await store.refuseOrder(order(refused), because: .noPrice)
        let next = UUID()

        try await store.trade(order(next)) { wallet, completed throws(TradeError) in
            #expect(wallet == after)
            #expect(completed == [filled, refused])
            return fill(next)
        }
    }

    @Test(arguments: StoreKind.allCases)
    func aUsedIDIsRefusedEvenIfTheDecisionDoesNotCheck(kind: StoreKind) async throws {
        let store = try kind.makeStore()
        let id = UUID()
        try await store.fillOrder(id)

        await #expect(throws: TradeError.duplicateTrade) {
            try await store.trade(order(id)) { _, _ throws(TradeError) in
                fill(id)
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

    @Test(arguments: StoreKind.allCases)
    func ordersAtTheSameMomentCannotSpendMoreThanTheBalance(kind: StoreKind) async throws {
        let store = try kind.makeStore(wallet: Wallet(usd: 1_000, btc: 0))

        let statuses = try await withThrowingTaskGroup(of: TradeStatus.self) { group in
            for _ in 0..<20 {
                group.addTask {
                    let id = UUID()
                    let record = try await store.trade(order(id)) { wallet, _ throws(TradeError) in
                        try spend(100, id: id, from: wallet)
                    }
                    return record.status
                }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }

        #expect(statuses.filter { $0 == .filled }.count == 10)
        #expect(statuses.filter { $0 == .refused(.insufficientUSD) }.count == 10)
        #expect(try await store.wallet() == Wallet(usd: 0, btc: 10))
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
