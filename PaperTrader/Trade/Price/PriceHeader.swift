import Market
import SwiftUI

struct PriceHeader: View {
    let price: Decimal?
    let isOld: Bool
    let connection: ConnectionState

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(TradeText.btcPrice)
                .font(.appCaption)
                .foregroundStyle(Color(.textSecondary))
            priceText
                .font(.appPrice)
                .monospacedDigit()
            HStack(spacing: Spacing.l) {
                statusLabel(connection.label, symbol: connection.symbolName)
                if isOld {
                    statusLabel(TradeText.oldPrice, symbol: AppSymbol.oldPrice)
                }
            }
            .font(.appCaption)
            .foregroundStyle(Color(.textSecondary))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension PriceHeader {
    @ViewBuilder private var priceText: some View {
        if let price {
            Text(verbatim: DisplayFormat.usd(price))
                .foregroundStyle(isOld ? Color(.textSecondary) : Color.primary)
        } else {
            Text(verbatim: TradeText.missingValue)
                .accessibilityLabel(Text(TradeText.noPrice))
        }
    }

    private func statusLabel(_ title: LocalizedStringResource, symbol: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
        }
    }
}

#Preview("Live") {
    PriceHeader(price: 48_000, isOld: false, connection: .connected)
        .padding(Spacing.xl)
}

#Preview("Old price") {
    PriceHeader(price: 48_000, isOld: true, connection: .reconnecting(attempt: 1))
        .padding(Spacing.xl)
}

#Preview("No price") {
    PriceHeader(price: nil, isOld: false, connection: .connecting)
        .padding(Spacing.xl)
}
