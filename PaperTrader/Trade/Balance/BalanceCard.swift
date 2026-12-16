import Model
import SwiftUI

struct BalanceCard: View {
    let wallet: Wallet
    let portfolioValue: Money?

    var body: some View {
        VStack(spacing: Spacing.l) {
            BalanceRow(
                title: .tradeUsdBalance,
                value: DisplayFormat.usd(wallet.usdBalance.amount)
            )
            BalanceRow(
                title: .tradeBtcBalance,
                value: DisplayFormat.btc(wallet.btcBalance.amount)
            )
            Divider()
            BalanceRow(
                title: .tradePortfolioValue,
                value: portfolioValue.map { DisplayFormat.usd($0.amount) }
                    ?? DisplayFormat.missingValue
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
