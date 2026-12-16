import Market
import Model

protocol MarketRepository: Sendable {
    func prices() async -> AsyncStream<PriceState>
    func candles() async -> AsyncStream<CandleSet>
    func connections() async -> AsyncStream<ConnectionState>
    func select(_ interval: CandleInterval) async
    func reload() async
    func resume() async
    func pause() async
}

actor LiveMarketRepository: MarketRepository {
    private var priceBroadcast = Broadcast<PriceState>()
    private var candleBroadcast = Broadcast<CandleSet>()
    private var connectionBroadcast = Broadcast<ConnectionState>()
    private var readingTasks: [Task<Void, Never>] = []
    private let market: any LiveMarket

    init(market: any LiveMarket) {
        self.market = market
    }

    func prices() -> AsyncStream<PriceState> {
        priceBroadcast.stream()
    }

    func candles() -> AsyncStream<CandleSet> {
        candleBroadcast.stream()
    }

    func connections() -> AsyncStream<ConnectionState> {
        connectionBroadcast.stream()
    }

    func select(_ interval: CandleInterval) async {
        await market.select(interval)
    }

    func reload() async {
        await market.reload()
    }

    func resume() async {
        startReading()
        await market.resume()
    }

    func pause() async {
        await market.pause()
    }
}

extension LiveMarketRepository {
    // Started once and never cancelled: cancelling a market stream ends it for good.
    private func startReading() {
        guard readingTasks.isEmpty else {
            return
        }
        let prices = market.prices
        let candles = market.candles
        let connections = market.connections
        readingTasks = [
            Task {
                for await price in prices {
                    priceBroadcast.send(price)
                }
            },
            Task {
                for await set in candles {
                    candleBroadcast.send(set)
                }
            },
            Task {
                for await state in connections {
                    connectionBroadcast.send(state)
                }
            },
        ]
    }
}
