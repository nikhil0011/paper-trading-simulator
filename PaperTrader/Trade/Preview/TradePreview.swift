#if DEBUG
    import Factory
    import Foundation
    import Market
    import Model
    import SwiftUI

    // Fixed data for previews, so they never touch the saved wallet or the live feed.
    struct TradePreview<Content: View>: View {
        @State private var model: TradeViewModel
        private let amount: String
        private let submits: Bool
        private let content: (TradeViewModel) -> Content

        var body: some View {
            content(model)
                .font(.appBody)
                .task {
                    await model.onAction(.load)
                    await model.onAction(.watchConnection)
                    await model.onAction(.watchPrice)
                    model.draft.amountText = amount
                    if submits {
                        await model.onAction(.submit)
                    }
                }
        }

        init(
            amount: String,
            refusal: TradeError? = nil,
            @ViewBuilder content: @escaping (TradeViewModel) -> Content
        ) {
            Self.useFixedData(refusal: refusal)
            _model = State(
                initialValue: TradeViewModel(priceRefreshInterval: .zero, loaderDuration: .zero)
            )
            self.amount = amount
            submits = refusal != nil
            self.content = content
        }

        static func useFixedData(refusal: TradeError? = nil) {
            Container.shared.tradingRepository.register {
                PreviewTradingRepository(refusal: refusal)
            }
            Container.shared.marketRepository.register {
                PreviewMarketRepository(price: .preview)
            }
        }
    }

    extension Wallet {
        static let preview = Wallet(usd: 7_500, btc: 1)
    }

    extension PriceState {
        static var preview: PriceState {
            .fresh(PriceSnapshot(price: 48_000, receivedAt: .now))
        }
    }

    private struct PreviewTradingRepository: TradingRepository {
        let refusal: TradeError?

        func wallet() -> Wallet {
            .preview
        }

        func trades() -> [TradeRecord] {
            []
        }

        func trade(
            id: UUID,
            side: TradeSide,
            amount: Decimal,
            shownPrice: Decimal?
        ) -> TradeRecord {
            TradeRecord(
                id: id,
                number: 1,
                side: side,
                status: refusal.map { .refused($0) } ?? .filled,
                btcAmount: nil,
                usdAmount: nil,
                price: shownPrice,
                realisedProfit: nil,
                executedAt: Date()
            )
        }

        func reset() {}
    }

    private struct PreviewMarketRepository: MarketRepository {
        let price: PriceState

        func prices() -> AsyncStream<PriceState> {
            only(price)
        }

        func connections() -> AsyncStream<ConnectionState> {
            only(.connected)
        }

        func candles() -> AsyncStream<CandleSet> {
            only(CandleSet(candles: Candle.preview, interval: .standard))
        }

        func select(_ interval: CandleInterval) {}

        func reload() {}

        func resume() {}

        func pause() {}

        private func only<Value: Sendable>(_ value: Value) -> AsyncStream<Value> {
            AsyncStream { output in
                output.yield(value)
                output.finish()
            }
        }
    }
#endif
