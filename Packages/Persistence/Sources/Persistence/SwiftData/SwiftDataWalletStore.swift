import Foundation
import Model
import SwiftData

typealias ContextSave = @Sendable (ModelContext) throws -> Void

public actor SwiftDataWalletStore: WalletStore {
    private static let opening = NSLock()
    private let container: ModelContainer
    private let startingWallet: Wallet
    private let save: ContextSave

    public init(url: URL, startingWallet: Wallet = .starting) throws {
        try self.init(url: url, startingWallet: startingWallet) { context in
            try context.save()
        }
    }

    // Lets a test make a save fail: a real failure cannot be produced on demand.
    init(url: URL, startingWallet: Wallet = .starting, save: @escaping ContextSave) throws {
        container = try Self.makeContainer(url: url)
        self.startingWallet = startingWallet
        self.save = save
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
        try save(context)
        return answer.record
    }

    public func reset() throws {
        let context = newContext()
        for trade in try context.fetch(FetchDescriptor<TradeModel>()) {
            context.delete(trade)
        }
        for wallet in try context.fetch(FetchDescriptor<WalletModel>()) {
            context.delete(wallet)
        }
        context.insert(WalletModel(.starting))
        try save(context)
    }
}

extension SwiftDataWalletStore {
    private func newContext() -> ModelContext {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func savedWallet(in context: ModelContext) throws -> WalletModel? {
        try context.fetch(FetchDescriptor<WalletModel>()).first
    }
}
