import Model
import SwiftUI

struct ChartView: View {
    @State private var model: ChartViewModel

    var body: some View {
        content
            .frame(height: ChartSize.height)
            .card()
            .task {
                await model.onAction(.watchCandles)
            }
    }

    init(model: ChartViewModel = ChartViewModel()) {
        _model = State(initialValue: model)
    }
}

extension ChartView {
    @ViewBuilder private var content: some View {
        if model.candles.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text(CommonText.loading))
        } else {
            CandleChart(candles: model.candles, interval: .standard)
        }
    }
}

private enum ChartSize {
    static let height: CGFloat = 220
}
