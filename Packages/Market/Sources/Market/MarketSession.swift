import Model

/// The live market: the price from one socket, the candles from REST and a second socket.
public actor MarketSession: LiveMarket {
    public nonisolated let candles: AsyncStream<CandleSet>
    public nonisolated let prices: AsyncStream<PriceState>
    public nonisolated let connections: AsyncStream<ConnectionState>
    let candleSync: CandleSync
    private var feedListeningTasks: [Task<Void, Never>] = []
    private let connectionOutput: AsyncStream<ConnectionState>.Continuation
    private let priceFeed: SocketFeed
    private let candleFeed: SocketFeed
    private let tracker: PriceTracker

    public init(loader: CandleLoader, interval: CandleInterval = .standard) {
        self.init(
            priceFeed: .trades(for: .btcUSD),
            candleFeed: .candles(for: .btcUSD, interval: interval),
            loader: loader,
            interval: interval
        )
    }

    init(
        priceFeed: SocketFeed,
        candleFeed: SocketFeed,
        loader: CandleLoader,
        interval: CandleInterval,
        sleep: @escaping Sleep = taskSleep
    ) {
        self.priceFeed = priceFeed
        self.candleFeed = candleFeed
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
        guard feedListeningTasks.isEmpty else {
            return
        }
        let priceEvents = priceFeed.events()
        let candleEvents = candleFeed.events()
        feedListeningTasks = [
            Task {
                await listenForPrices(priceEvents)
            },
            Task {
                await listenForCandles(candleEvents)
            },
        ]
        await candleSync.loadOverREST()
    }

    public func pause() async {
        feedListeningTasks.forEach {
            $0.cancel()
        }
        feedListeningTasks = []
        await candleSync.stopRetrying()
        await tracker.markDisconnected()
    }

    public func priceForTrade() async -> PriceSnapshot? {
        await tracker.freshPrice()
    }
}

extension MarketSession {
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
