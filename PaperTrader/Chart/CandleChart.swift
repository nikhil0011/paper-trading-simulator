import Charts
import Model
import SwiftUI

struct CandleChart: View {
    let candles: [Candle]
    let interval: CandleInterval

    var body: some View {
        Chart(candles, id: \.openTime) { candle in
            if candle.close >= candle.open {
                hollowBody(candle)
            } else {
                filledBody(candle)
            }
        }
        .chartXScale(domain: timeRange)
        .chartYScale(domain: priceRange)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) {
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour().minute())
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing) {
                AxisGridLine()
                AxisValueLabel(
                    format: FloatingPointFormatStyle<Double>.Currency(code: Currency.usd.code)
                        .precision(.fractionLength(0))
                )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ChartText.priceChart))
        .accessibilityValue(Text(verbatim: latestPrice))
    }
}

extension CandleChart {
    private var halfBody: TimeInterval {
        interval.seconds * 0.35
    }

    private var timeRange: ClosedRange<Date> {
        let first = candles.first?.openTime ?? .now
        let last = candles.last?.openTime ?? first
        return first.addingTimeInterval(
            -interval.seconds
        )...last.addingTimeInterval(
            interval.seconds
        )
    }

    private var priceRange: ClosedRange<Double> {
        let low = candles.map { plotted($0.low) }.min() ?? 0
        let high = candles.map { plotted($0.high) }.max() ?? 0
        let margin = max((high - low) * 0.05, 1)
        return (low - margin)...(high + margin)
    }

    private var latestPrice: String {
        candles.last.map { DisplayFormat.usd($0.close) } ?? TradeText.missingValue
    }

    // Up: an outline, so it differs from down by shape as well as colour.
    @ChartContentBuilder
    private func hollowBody(_ candle: Candle) -> some ChartContent {
        let left = candle.openTime.addingTimeInterval(-halfBody)
        let right = candle.openTime.addingTimeInterval(halfBody)
        line(at: candle.openTime, from: candle.low, to: candle.open, color: Color(.up))
        line(at: candle.openTime, from: candle.close, to: candle.high, color: Color(.up))
        line(at: left, from: candle.open, to: candle.close, color: Color(.up))
        line(at: right, from: candle.open, to: candle.close, color: Color(.up))
        ForEach([candle.open, candle.close], id: \.self) { price in
            RuleMark(
                xStart: .value("Time", left),
                xEnd: .value("Time", right),
                y: .value("Price", plotted(price))
            )
            .foregroundStyle(Color(.up))
        }
    }

    @ChartContentBuilder
    private func filledBody(_ candle: Candle) -> some ChartContent {
        line(at: candle.openTime, from: candle.low, to: candle.high, color: Color(.down))
        RectangleMark(
            xStart: .value("Time", candle.openTime.addingTimeInterval(-halfBody)),
            xEnd: .value("Time", candle.openTime.addingTimeInterval(halfBody)),
            yStart: .value("Open", plotted(candle.open)),
            yEnd: .value("Close", plotted(candle.close))
        )
        .foregroundStyle(Color(.down))
    }

    private func line(
        at time: Date,
        from start: Decimal,
        to end: Decimal,
        color: Color
    ) -> some ChartContent {
        RuleMark(
            x: .value("Time", time),
            yStart: .value("Price", plotted(start)),
            yEnd: .value("Price", plotted(end))
        )
        .foregroundStyle(color)
    }

    private func plotted(_ price: Decimal) -> Double {
        NSDecimalNumber(decimal: price).doubleValue
    }
}

#if DEBUG
    #Preview {
        CandleChart(candles: Candle.preview, interval: .standard)
            .frame(height: 220)
            .padding(Spacing.xl)
    }
#endif
