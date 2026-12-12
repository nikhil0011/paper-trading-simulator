import Foundation
import Model

public actor PriceFeed {
    public nonisolated let messages: AsyncStream<ReceivedMessage>
    public nonisolated let states: AsyncStream<ConnectionState>
    private(set) var state = ConnectionState.connecting
    private var socket: (any PriceSocket)?
    private var running: Task<Void, Never>?
    private let output: AsyncStream<ReceivedMessage>.Continuation
    private let stateOutput: AsyncStream<ConnectionState>.Continuation
    private let makeSocket: @Sendable () async -> any PriceSocket
    private let backoff: Backoff
    private let time: any TimeProvider
    private let pauseBeforeRetry: @Sendable (Duration) async throws -> Void
    private let logger = makeLogger(category: "Market")

    init(
        makeSocket: @escaping @Sendable () async -> any PriceSocket,
        backoff: Backoff,
        time: any TimeProvider = ContinuousTimeProvider(),
        pauseBeforeRetry: @escaping @Sendable (Duration) async throws -> Void = {
            try await Task.sleep(for: $0)
        }
    ) {
        self.makeSocket = makeSocket
        self.backoff = backoff
        self.time = time
        self.pauseBeforeRetry = pauseBeforeRetry
        (messages, output) = AsyncStream.makeStream(of: ReceivedMessage.self)
        (states, stateOutput) = AsyncStream.makeStream(of: ConnectionState.self)
    }

    public init(makeSocket: @escaping @Sendable () async -> any PriceSocket) {
        self.init(makeSocket: makeSocket, backoff: .standard)
    }

    public static func candles(for symbol: Symbol, interval: CandleInterval) -> PriceFeed {
        let url = ExchangeEndpoints.binance.candleStream(for: symbol, interval: interval)
        return PriceFeed {
            URLSessionPriceSocket(url: url)
        }
    }

    public func start() {
        guard running == nil else {
            return
        }
        running = Task {
            await run()
        }
    }

    public func stop() async {
        let loop = running
        running = nil
        loop?.cancel()
        await closeSocket()
        await loop?.value
    }

    private func run() async {
        setState(.connecting)
        var failures = 0
        while !Task.isCancelled {
            await connectAndRead { failures = 0 }
            await closeSocket()
            guard !Task.isCancelled else {
                return
            }
            setState(.reconnecting(attempt: failures + 1))
            do {
                try await pauseBeforeRetry(backoff.delay(forFailures: failures))
            } catch {
                return
            }
            failures += 1
        }
    }

    private func connectAndRead(onMessage: () -> Void) async {
        let connection = await makeSocket()
        socket = connection
        do {
            try await connection.connect()
            setState(.connected)
            for try await message in connection.messages() {
                onMessage()
                output.yield(ReceivedMessage(data: message, receivedAt: time.now))
            }
        } catch {
            logger.debug("socket ended: \(String(describing: error), privacy: .public)")
        }
    }

    private func closeSocket() async {
        guard let open = socket else {
            return
        }
        socket = nil
        await open.close()
    }

    private func setState(_ new: ConnectionState) {
        state = new
        stateOutput.yield(new)
    }

    public struct ReceivedMessage: Sendable {
        public let data: Data
        public let receivedAt: ContinuousClock.Instant
    }
}
