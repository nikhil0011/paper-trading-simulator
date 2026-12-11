import Foundation
import Model
import SwiftData

/// Create one per database: the actor can only queue its own requests.
public actor SwiftDataWalletStore: WalletStore {
    // SwiftData can crash when two databases create their tables at the same moment.
    private static let opening = NSLock()

    // Not `@ModelActor`: one created from the main actor does its work on the main thread.
    private let container: ModelContainer
    /// What the store holds before its first trade.
    private let startingWallet: Wallet

    public init(url: URL, startingWallet: Wallet = .starting) throws {
        container = try Self.makeContainer(url: url)
        self.startingWallet = startingWallet
    }

    static func makeContainer(url: URL) throws -> ModelContainer {
        try opening.withLock {
            try ModelContainer(
                for: Schema(versionedSchema: WalletSchemaV1.self),
                migrationPlan: WalletMigrationPlan.self,
                configurations: ModelConfiguration(url: url)
            )
        }
    }

    public func wallet() throws -> Wallet {
        try savedWallet(in: newContext())?.wallet() ?? startingWallet
    }

    public func trades() throws -> [TradeRecord] {
        let oldestFirst = FetchDescriptor<TradeModel>(sortBy: [SortDescriptor(\.number)])
        return try newContext().fetch(oldestFirst).map { try $0.record() }
    }

    /// One context and one save, so the wallet and the history change together or not at all.
    @discardableResult
    public func trade(_ order: TradeOrder, decide: TradeDecision) throws -> TradeRecord {
        let context = newContext()
        let row = try savedWallet(in: context)
        let history = try context.fetch(FetchDescriptor<TradeModel>())
        let answer = try TradeAnswer(
            to: order,
            wallet: try row?.wallet() ?? startingWallet,
            answered: Set(history.map(\.orderID)),
            number: history.count + 1,
            decide: decide
        )
        context.insert(TradeModel(answer.record))
        if let row {
            row.update(from: answer.wallet)
        } else {
            context.insert(WalletModel(answer.wallet))
        }
        try context.save()
        return answer.record
    }

    public func reset() throws {
        let context = newContext()
        // Row by row: a batch delete would not wait for the save.
        for trade in try context.fetch(FetchDescriptor<TradeModel>()) {
            context.delete(trade)
        }
        for wallet in try context.fetch(FetchDescriptor<WalletModel>()) {
            context.delete(wallet)
        }
        context.insert(WalletModel(.starting))
        try context.save()
    }

    /// A new one each time, so changes left behind by a failure cannot reach a later save.
    private func newContext() -> ModelContext {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func savedWallet(in context: ModelContext) throws -> WalletModel? {
        try context.fetch(FetchDescriptor<WalletModel>()).first
    }
}
