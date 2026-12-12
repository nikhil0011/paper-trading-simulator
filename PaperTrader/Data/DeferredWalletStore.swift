import Foundation
import Model
import Persistence

// Opens the database on first use, so a failure reaches the caller as an error.
actor DeferredWalletStore: WalletStore {
    private var openedStore: SwiftDataWalletStore?
    private let url: URL

    init(url: URL) {
        self.url = url
    }

    func wallet() async throws -> Wallet {
        try await store().wallet()
    }

    func trades() async throws -> [TradeRecord] {
        try await store().trades()
    }

    @discardableResult
    func trade(_ order: TradeOrder, decide: TradeDecision) async throws -> TradeRecord {
        try await store().trade(order, decide: decide)
    }

    func reset() async throws {
        try await store().reset()
    }
}

extension DeferredWalletStore {
    private func store() throws -> SwiftDataWalletStore {
        if let openedStore {
            return openedStore
        }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let store = try SwiftDataWalletStore(url: url)
        openedStore = store
        return store
    }
}
