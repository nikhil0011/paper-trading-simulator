import SwiftUI

struct BalanceRow: View {
    let title: LocalizedStringResource
    let value: String

    var body: some View {
        LabeledContent {
            Text(verbatim: value)
                .font(.appBodyStrong)
                .foregroundStyle(Color.primary)
                .monospacedDigit()
        } label: {
            Text(title)
                .font(.appBody)
                .foregroundStyle(Color(.textSecondary))
        }
    }
}

#Preview {
    BalanceRow(title: TradeText.usdBalance, value: DisplayFormat.usd(10_000))
        .padding(Spacing.xl)
}
