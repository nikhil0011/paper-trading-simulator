import Model
import SwiftUI

struct BalanceCard: View {
    let wallet: Wallet
    let portfolioValue: Money?

    var body: some View {
        VStack(spacing: Spacing.l) {
            BalanceRow(
                title: TradeText.usdBalance,
                value: DisplayFormat.usd(wallet.usdBalance.amount)
            )
            BalanceRow(
                title: TradeText.btcBalance,
                value: DisplayFormat.btc(wallet.btcBalance.amount)
            )
            Divider()
            BalanceRow(
                title: TradeText.portfolioValue,
                value: portfolioValue.map { DisplayFormat.usd($0.amount) } ?? TradeText.missingValue
            )
        }
        .card()
    }
}

#Preview("With a price") {
    BalanceCard(wallet: .starting, portfolioValue: Money(10_000, .usd))
        .padding(Spacing.xl)
        .background(Color(.screenBackground))
}

#Preview("Without a price") {
    BalanceCard(wallet: .starting, portfolioValue: nil)
        .padding(Spacing.xl)
        .background(Color(.screenBackground))
}
