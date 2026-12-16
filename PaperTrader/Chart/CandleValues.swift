import Model
import SwiftUI

struct CandleValues: View {
    let candle: Candle
    let interval: CandleInterval

    // A daily candle is a day in UTC, so it has no time and no local date.
    private var timeFormat: Date.FormatStyle {
        interval == .oneDay
            ? Date.FormatStyle(timeZone: .gmt).day().month()
            : .dateTime.day().month().hour().minute()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(candle.openTime, format: timeFormat)
                .foregroundStyle(Color(.textSecondary))
            ViewThatFits(in: .horizontal) {
                Grid(alignment: .leading, horizontalSpacing: Spacing.l, verticalSpacing: Spacing.xs)
                {
                    GridRow {
                        value(.chartOpen, candle.open)
                        value(.chartHigh, candle.high)
                    }
                    GridRow {
                        value(.chartLow, candle.low)
                        value(.chartClose, candle.close)
                    }
                }
                VStack(spacing: Spacing.xs) {
                    value(.chartOpen, candle.open)
                    value(.chartHigh, candle.high)
                    value(.chartLow, candle.low)
                    value(.chartClose, candle.close)
                }
            }
        }
        .font(.appCaption)
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension CandleValues {
    private func value(_ title: LocalizedStringResource, _ price: Decimal) -> some View {
        LabeledContent {
            Text(verbatim: DisplayFormat.usd(price))
                .foregroundStyle(Color.primary)
        } label: {
            Text(title)
                .foregroundStyle(Color(.textSecondary))
        }
    }
}

#if DEBUG
    #Preview {
        CandleValues(candle: Candle.preview[0], interval: .standard)
            .padding(Spacing.xl)
    }
#endif
