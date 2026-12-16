import Model
import SwiftUI

struct HistoryView: View {
    @State private var model: HistoryViewModel

    var body: some View {
        ScreenContainer(
            state: model.viewState,
            reload: {
                await model.onAction(.load)
            },
            content: { trades in
                LazyVStack(spacing: Spacing.l) {
                    ForEach(trades, id: \.id) { trade in
                        HistoryRow(trade: trade)
                    }
                }
            }
        )
        .background(Color(.screenBackground))
        .navigationTitle(Text(HistoryText.title))
        .task {
            await model.onAction(.load)
        }
    }

    init(model: HistoryViewModel = HistoryViewModel()) {
        _model = State(initialValue: model)
    }
}

#if DEBUG
    #Preview {
        TradePreview<EmptyView>.useFixedData()
        return NavigationStack {
            HistoryView()
        }
    }
#endif
