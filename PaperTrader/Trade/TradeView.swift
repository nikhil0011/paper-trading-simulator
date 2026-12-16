import Model
import SwiftUI

struct TradeView: View {
    @State private var model: TradeViewModel

    var body: some View {
        NavigationStack {
            ScreenContainer(
                state: model.viewState,
                reload: {
                    await model.onAction(.refresh)
                },
                content: { wallet in
                    TradeContentView(wallet: wallet, model: model)
                }
            )
            .scrollDismissesKeyboard(.interactively)
            .background(Color(.screenBackground))
            .overlay(alignment: .bottom) {
                toast
            }
            .animation(.default, value: model.successMessage)
            .navigationTitle(Text(TradeText.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        HistoryView()
                    } label: {
                        Label {
                            Text(HistoryText.title)
                        } icon: {
                            Image(systemName: AppSymbol.history)
                        }
                    }
                }
            }
        }
        .font(.appBody)
        .task {
            await model.onAction(.load)
        }
        .task {
            await model.onAction(.watchPrice)
        }
        .task {
            await model.onAction(.watchConnection)
        }
        .task(id: model.successMessage) {
            await dismissToastLater()
        }
    }

    init(model: TradeViewModel = TradeViewModel()) {
        _model = State(initialValue: model)
    }
}

extension TradeView {
    @ViewBuilder private var toast: some View {
        if let message = model.successMessage {
            Toast(message: message)
                .padding(.horizontal, Spacing.xxl)
                .padding(.bottom, Spacing.l)
                .transition(.scale.combined(with: .opacity))
        }
    }

    private func dismissToastLater() async {
        guard let message = model.successMessage else {
            return
        }
        AccessibilityNotification.Announcement(String(localized: message)).post()
        do {
            try await Task.sleep(for: .seconds(3))
            await model.onAction(.dismissSuccess)
        } catch {
            return
        }
    }
}

#if DEBUG
    #Preview {
        TradePreview<EmptyView>.useFixedData()
        return TradeView()
    }
#endif
