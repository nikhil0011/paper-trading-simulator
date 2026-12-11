import Foundation
import Model

/// What an order leads to. Every store uses this, so a store only loads and saves.
struct TradeAnswer {
    let record: TradeRecord
    let wallet: Wallet

    /// Throws only for a repeat, which must not be saved.
    init(
        to order: TradeOrder,
        wallet current: Wallet,
        answered: Set<UUID>,
        number: Int,
        decide: TradeDecision
    ) throws(TradeError) {
        guard !answered.contains(order.id) else {
            throw .duplicateTrade
        }
        do {
            let result = try decide(current, answered)
            record = TradeRecord(filled: result, order: order, number: number)
            wallet = result.wallet
        } catch .duplicateTrade {
            throw .duplicateTrade
        } catch {
            record = TradeRecord(refused: error, order: order, number: number)
            wallet = current
        }
    }
}
