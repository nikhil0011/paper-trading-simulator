import Model

extension TradeRecord {
    /// Shared by every store, so they cannot record a trade differently.
    init(filled result: TradeResult, order: TradeOrder, number: Int) {
        self.init(
            id: order.id,
            number: number,
            side: result.side,
            status: .filled,
            btcAmount: result.btcAmount,
            usdAmount: result.usdAmount,
            price: result.price,
            realisedProfit: result.realisedProfit,
            executedAt: order.date
        )
    }

    init(refused error: TradeError, order: TradeOrder, number: Int) {
        self.init(
            id: order.id,
            number: number,
            side: order.side,
            status: .refused(error),
            btcAmount: order.side == .sell ? Money(order.amount, .btc) : nil,
            usdAmount: order.side == .buy ? Money(order.amount, .usd) : nil,
            price: order.price,
            realisedProfit: nil,
            executedAt: order.date
        )
    }
}
