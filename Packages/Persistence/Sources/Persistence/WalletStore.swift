import Foundation
import Model

public typealias TradeDecision =
    @Sendable (Wallet, Set<UUID>) throws(TradeError) -> TradeResult

public protocol WalletStore: Sendable {
    func wallet() async throws -> Wallet

    /// Oldest first, refused trades included.
    func trades() async throws -> [TradeRecord]

    /// A refusal is saved and returned; a repeated ID is thrown and not saved.
    @discardableResult
    func trade(
        _ order: TradeOrder,
        decide: TradeDecision
    ) async throws -> TradeRecord

    func reset() async throws
}
