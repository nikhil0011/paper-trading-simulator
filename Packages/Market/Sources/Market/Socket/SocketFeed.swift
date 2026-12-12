import Foundation
import Model

public actor SocketFeed {
    /// A connection that stayed up this long starts the backoff again.
    private static let stableAfter = Duration.seconds(30)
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
    }

    public init(makeSocket: @escaping @Sendable () async -> any PriceSocket) {
        self.init(makeSocket: makeSocket, backoff: .standard)
    }

    public static func trades(for symbol: Symbol) -> SocketFeed {
        let url = ExchangeEndpoints.binance.tradeStream(for: symbol)
        return SocketFeed {
            URLSessionPriceSocket(url: url)
        }
    }

    public static func candles(for symbol: Symbol, interval: CandleInterval) -> SocketFeed {
        let url = ExchangeEndpoints.binance.candleStream(for: symbol, interval: interval)
        return SocketFeed {
            URLSessionPriceSocket(url: url)
        }
    }

    /// Each call opens its own connection, which closes when the reader stops.
    public nonisolated func events() -> AsyncStream<Event> {
        let (stream, output) = AsyncStream.makeStream(of: Event.self)
        let loop = Task {
            await run(output)
        }
        output.onTermination = { _ in loop.cancel() }
        return stream
    }

    public enum Event: Sendable {
        case state(ConnectionState)
        case message(ReceivedMessage)
    }

    public struct ReceivedMessage: Sendable {
        public let data: Data
        public let receivedAt: ContinuousClock.Instant
    }

    private enum Outcome {
        case stable
        case failed
    }
}

extension SocketFeed {
    private func run(_ output: AsyncStream<Event>.Continuation) async {
        defer {
            output.finish()
        }
        output.yield(.state(.connecting))
        var failures = 0
        while !Task.isCancelled {
            let outcome = await connectOnce(output)
            guard !Task.isCancelled else {
                return
            }
            if outcome == .stable {
                failures = 0
            }
            output.yield(.state(.reconnecting(attempt: failures + 1)))
            do {
                try await pauseBeforeRetry(backoff.delay(forFailures: failures))
            } catch {
                return
            }
            failures += 1
        }
    }

    private func connectOnce(_ output: AsyncStream<Event>.Continuation) async -> Outcome {
        let socket = await makeSocket()
        guard !Task.isCancelled else {
            await socket.close()
            return .failed
        }
        // Closing is what ends a connect or a read that does not watch for cancellation.
        let outcome = await withTaskCancellationHandler {
            await read(socket, into: output)
        } onCancel: {
            Task {
                await socket.close()
            }
        }
        await socket.close()
        return outcome
    }

    private func read(
        _ socket: any PriceSocket,
        into output: AsyncStream<Event>.Continuation
    ) async -> Outcome {
        var connectedAt: ContinuousClock.Instant?
        do {
            try await socket.connect()
            connectedAt = time.now
            output.yield(.state(.connected))
            for try await data in socket.messages() {
                output.yield(.message(ReceivedMessage(data: data, receivedAt: time.now)))
            }
        } catch {
            logger.debug("socket ended: \(String(describing: error), privacy: .public)")
        }
        guard
            let connectedAt,
            connectedAt.duration(to: time.now) >= Self.stableAfter
        else {
            return .failed
        }
        return .stable
    }
}
