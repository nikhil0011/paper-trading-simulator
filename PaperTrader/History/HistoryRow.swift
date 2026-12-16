import Model
import SwiftUI

struct HistoryRow: View {
    let trade: TradeRecord

    private var refusal: TradeError? {
        if case .refused(let reason) = trade.status {
            reason
        } else {
            nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(trade.side.title)
                .font(.appBodyStrong)
            Text(verbatim: DisplayFormat.dateTime(trade.executedAt))
                .font(.appCaption)
                .foregroundStyle(Color(.textSecondary))
            if let refusal {
                Label {
                    Text(.historyRefused)
                } icon: {
                    Image(systemName: AppSymbol.refused)
                }
                .foregroundStyle(Color(.down))
                Text(refusal.message)
                    .font(.appCaption)
                    .foregroundStyle(Color(.textSecondary))
            }
            if let amount = trade.btcAmount {
                BalanceRow(title: .historyBtc, value: DisplayFormat.btc(amount.amount))
            }
            if let amount = trade.usdAmount {
                BalanceRow(title: .historyUsd, value: DisplayFormat.usd(amount.amount))
            }
            if refusal == nil, let price = trade.price {
                BalanceRow(title: .historyPrice, value: DisplayFormat.usd(price))
            }
            if let profit = trade.realisedProfit {
                BalanceRow(
                    title: .historyProfit,
                    value: DisplayFormat.signedUSD(profit.amount)
                )
            }
        }
        .card()
        .accessibilityElement(children: .combine)
    }
}
