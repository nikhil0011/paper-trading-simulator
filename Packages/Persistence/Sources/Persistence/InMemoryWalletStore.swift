import Foundation
import Model

/// For tests and previews: nothing survives a restart.
public actor InMemoryWalletStore: WalletStore {
    private var currentWallet: Wallet
    private var savedTrades: [TradeRecord] = []

    public init(wallet: Wallet = .starting) {
        currentWallet = wallet
    }

    public func wallet() -> Wallet {
        currentWallet
    }

    public func trades() -> [TradeRecord] {
        savedTrades
    }

    @discardableResult
    public func trade(_ order: TradeOrder, decide: TradeDecision) throws -> TradeRecord {
        let answer = try TradeAnswer(
            to: order,
            wallet: currentWallet,
            answered: Set(savedTrades.map(\.id)),
            number: savedTrades.count + 1,
            decide: decide
        )
        currentWallet = answer.wallet
        savedTrades.append(answer.record)
        return answer.record
    }

    public func reset() {
        currentWallet = .starting
        savedTrades = []
    }
}
