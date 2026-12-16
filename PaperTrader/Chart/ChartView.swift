import Model
import SwiftUI

struct ChartView: View {
    @State private var model: ChartViewModel

    var body: some View {
        VStack(spacing: Spacing.l) {
            IntervalPicker(selected: model.window.interval) { interval in
                Task {
                    await model.onAction(.select(interval))
                }
            }
            content
        }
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
        switch model.viewState {
        case .success:
            VStack(spacing: Spacing.l) {
                if let candle = model.selectedCandle ?? model.drawnCandles.last {
                    CandleValues(candle: candle, interval: model.window.interval)
                }
                chart
                    .frame(height: ChartSize.height)
            }
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity)
                .frame(height: ChartSize.height)
                .accessibilityLabel(Text(CommonText.loading))
        case .empty(let empty):
            message(empty.title)
        case .error(let error):
            message(error)
        }
    }

    private func message(_ title: LocalizedStringResource) -> some View {
        VStack(spacing: Spacing.l) {
            Text(title)
                .multilineTextAlignment(.center)
            Button {
                Task {
                    await model.onAction(.reload)
                }
            } label: {
                Text(CommonText.tryAgain)
            }
        }
        .frame(maxWidth: .infinity, minHeight: ChartSize.height)
    }

    private var chart: some View {
        CandleChart(
            candles: model.drawnCandles,
            window: model.window,
            scrollStart: $model.window.start,
            selectedTime: $model.selectedTime,
            selected: model.selectedCandle
        )
        .simultaneousGesture(pinch)
        .accessibilityZoomAction { action in
            zoom(by: action.direction == .zoomIn ? 2 : 0.5)
        }
        .overlay(alignment: .topLeading) {
            if !model.window.isAtLatest {
                latestButton
            }
        }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                Task {
                    await model.onAction(.zoom(value.magnification))
                }
            }
            .onEnded { _ in
                Task {
                    await model.onAction(.endZoom)
                }
            }
    }

    private var latestButton: some View {
        Button {
            Task {
                await model.onAction(.showLatest)
            }
        } label: {
            Label {
                Text(ChartText.latest)
            } icon: {
                Image(systemName: AppSymbol.latest)
            }
            .font(.appCaption)
        }
        .buttonStyle(.bordered)
        .tint(Color(.buttonPrimary))
        .controlSize(.small)
    }

    private func zoom(by magnification: Double) {
        Task {
            await model.onAction(.zoom(magnification))
            await model.onAction(.endZoom)
        }
    }
}

private enum ChartSize {
    static let height: CGFloat = 220
}
