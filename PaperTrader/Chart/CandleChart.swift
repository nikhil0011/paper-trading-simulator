import Charts
import Model
import SwiftUI

struct CandleChart: View {
    let candles: [Candle]
    let window: ChartWindow
    @Binding var scrollStart: Date
    @Binding var selectedTime: Date?
    let selected: Candle?

    var body: some View {
        Chart {
            if let selected {
                RuleMark(x: .value("Time", selected.openTime))
                    .foregroundStyle(Color(.selectionRule))
                    .lineStyle(StrokeStyle(lineWidth: Stroke.normal, dash: [Spacing.xs]))
            }
            ForEach(window.nearby(candles), id: \.openTime) { candle in
                if candle.close >= candle.open {
                    hollowBody(candle)
                } else {
                    filledBody(candle)
                }
            }
        }
        .chartXScale(domain: timeRange)
        .chartYScale(domain: priceRange)
        .chartScrollableAxes(.horizontal)
        .chartXVisibleDomain(length: window.length)
        .chartScrollPosition(x: $scrollStart)
        .chartXSelection(value: $selectedTime)
        .chartXAxis {
            AxisMarks(values: .stride(by: .minute, count: labelMinutes)) {
                AxisGridLine()
                AxisValueLabel(format: timeFormat, collisionResolution: .greedy)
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
        .accessibilityLabel(Text(.chartPriceChart))
        .accessibilityValue(Text(verbatim: latestPrice))
    }
}

extension CandleChart {
    private var halfBody: TimeInterval {
        window.drawnSeconds * 0.35
    }

    private var timeRange: ClosedRange<Date> {
        let first = candles.first?.openTime ?? .now
        let last = candles.last?.openTime ?? first
        let start = min(first, last.addingTimeInterval(-window.length))
        return start.addingTimeInterval(
            -window.interval.seconds
        )...last.addingTimeInterval(
            window.interval.seconds
        )
    }

    // Fits the candles on screen, so scrolling and zooming rescale the prices.
    private var priceRange: ClosedRange<Double> {
        let shown = window.visible(candles)
        let low = shown.map { plotted($0.low) }.min() ?? 0
        let high = shown.map { plotted($0.high) }.max() ?? 0
        let margin = max((high - low) * 0.05, 1)
        return (low - margin)...(high + margin)
    }

    // Four labels across the screen, whatever the interval.
    private var labelMinutes: Int {
        max(Int(window.length / 60 / 4), 1)
    }

    private var timeFormat: Date.FormatStyle {
        window.length > 2 * 24 * 60 * 60
            ? .dateTime.day().month()
            : .dateTime.hour(.defaultDigits(amPM: .omitted)).minute()
    }

    private var latestPrice: String {
        candles.last.map { DisplayFormat.usd($0.close) } ?? DisplayFormat.missingValue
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
        @Previewable @State var window = ChartWindow(interval: .standard)
        CandleChart(
            candles: Candle.preview,
            window: window,
            scrollStart: $window.start,
            selectedTime: .constant(nil),
            selected: nil
        )
        .frame(height: 220)
        .padding(Spacing.xl)
        .onAppear {
            if let newest = Candle.preview.last {
                window.update(newest: newest.openTime)
            }
        }
    }
#endif
