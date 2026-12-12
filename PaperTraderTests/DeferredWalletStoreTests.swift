import Foundation
import Model
import Testing

@testable import PaperTrader

private func temporaryFolder() -> URL {
    URL.temporaryDirectory.appending(path: UUID().uuidString)
}

struct DeferredWalletStoreTests {
    @Test func aNewDatabaseIsCreatedWithTheStartingWallet() async throws {
        let store = DeferredWalletStore(url: temporaryFolder().appending(path: "wallet.store"))

        #expect(try await store.wallet() == .starting)
    }

    @Test func aDatabaseThatCannotOpenIsAnError() async throws {
        let file = temporaryFolder()
        try Data().write(to: file)
        let store = DeferredWalletStore(url: file.appending(path: "wallet.store"))

        await #expect(throws: (any Error).self) {
            try await store.wallet()
        }
    }
}
