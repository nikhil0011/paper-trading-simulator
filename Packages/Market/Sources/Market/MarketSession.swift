import Model

/// The live market: the price from one socket, the candles from REST and a second socket.
public actor MarketSession: LiveMarket {
    public nonisolated let candles: AsyncStream<CandleSet>
    public nonisolated let prices: AsyncStream<PriceState>
    public nonisolated let connections: AsyncStream<ConnectionState>
    let candleSync: CandleSync
    private var priceListening: Task<Void, Never>?
    private var candleListening: Task<Void, Never>?
    private var interval: CandleInterval
    private let connectionOutput: AsyncStream<ConnectionState>.Continuation
    private let priceFeed: SocketFeed
    private let candleFeed: @Sendable (CandleInterval) -> SocketFeed
    private let tracker: PriceTracker

    public init(loader: CandleLoader, interval: CandleInterval = .standard) {
        self.init(
            priceFeed: .trades(for: .btcUSD),
            candleFeed: { .candles(for: .btcUSD, interval: $0) },
            loader: loader,
            interval: interval
        )
    }

    init(
        priceFeed: SocketFeed,
        candleFeed: @escaping @Sendable (CandleInterval) -> SocketFeed,
        loader: CandleLoader,
        interval: CandleInterval,
        sleep: @escaping Sleep = taskSleep
    ) {
        self.priceFeed = priceFeed
        self.candleFeed = candleFeed
        self.interval = interval
        let tracker = PriceTracker()
        self.tracker = tracker
        prices = tracker.states
        (connections, connectionOutput) = AsyncStream.newestOnly()
        let candleSync = CandleSync(
            loader: loader,
            interval: interval,
            sleep: sleep
        )
        self.candleSync = candleSync
        candles = candleSync.candles
    }

    public func resume() async {
        guard priceListening == nil else {
            return
        }
        let priceEvents = priceFeed.events()
        priceListening = Task {
            await listenForPrices(priceEvents)
        }
        startCandleFeed()
        await candleSync.loadOverREST()
    }

    public func pause() async {
        priceListening?.cancel()
        priceListening = nil
        candleListening?.cancel()
        candleListening = nil
        await candleSync.stopRetrying()
        await tracker.markDisconnected()
    }

    public func select(_ newInterval: CandleInterval) async {
        guard newInterval != interval else {
            return
        }
        interval = newInterval
        candleListening?.cancel()
        candleListening = nil
        await candleSync.select(newInterval)
        // Paused: resume() opens the socket and loads.
        guard priceListening != nil else {
            return
        }
        startCandleFeed()
        await candleSync.loadOverREST()
    }

    public func reload() async {
        guard priceListening != nil else {
            return
        }
        await candleSync.reload()
    }

    public func priceForTrade() async -> PriceSnapshot? {
        await tracker.freshPrice()
    }
}

extension MarketSession {
    private func startCandleFeed() {
        candleListening?.cancel()
        let events = candleFeed(interval).events()
        candleListening = Task {
            await listenForCandles(events)
        }
    }

    private func listenForPrices(_ events: AsyncStream<SocketFeed.Event>) async {
        for await event in events {
            guard !Task.isCancelled else {
                return
            }
            switch event {
            case .state(let state):
                if case .reconnecting = state {
                    await tracker.markDisconnected()
                }
                connectionOutput.yield(state)
            case .message(let message):
                await tracker.receive(message)
            }
        }
    }

    private func listenForCandles(_ events: AsyncStream<SocketFeed.Event>) async {
        for await event in events {
            guard !Task.isCancelled else {
                return
            }
            switch event {
            case .state(.connected):
                await candleSync.loadOverREST()
            case .state:
                break
            case .message(let message):
                await candleSync.mergeLiveCandle(message.data)
            }
        }
    }
}
