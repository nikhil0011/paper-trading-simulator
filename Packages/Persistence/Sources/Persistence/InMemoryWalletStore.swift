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
    public func trade(
        _ order: TradeOrder,
        decide: TradeDecision
    ) throws -> TradeRecord {
        let completed = Set(savedTrades.map(\.id))
        let number = savedTrades.count + 1
        let record: TradeRecord
        do {
            let result = try decide(currentWallet, completed)
            currentWallet = result.wallet
            record = TradeRecord(filled: result, order: order, number: number)
        } catch .duplicateTrade {
            throw TradeError.duplicateTrade
        } catch {
            record = TradeRecord(refused: error, order: order, number: number)
        }
        savedTrades.append(record)
        return record
    }

    public func reset() {
        currentWallet = .starting
        savedTrades = []
    }
}
