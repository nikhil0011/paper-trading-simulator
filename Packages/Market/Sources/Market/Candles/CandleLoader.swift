import Model

/// Keeps the last good candles in memory, so a failed load never empties the chart.
public actor CandleLoader {
    private static let maximumCount = 1_000
    private var entries: [Key: Entry] = [:]
    private let service: CandleService
    private let time: any TimeProvider

    public init(service: CandleService, time: any TimeProvider = ContinuousTimeProvider()) {
        self.service = service
        self.time = time
    }

    /// Ends after the last update.
    public func updates(
        for symbol: Symbol,
        interval: CandleInterval,
        policy: FetchPolicy
    ) -> AsyncStream<CandleUpdate> {
        let (stream, continuation) = AsyncStream.makeStream(of: CandleUpdate.self)
        let key = Key(symbol: symbol, interval: interval)
        let work = Task {
            await run(key, policy, continuation)
        }
        continuation.onTermination = { _ in work.cancel() }
        return stream
    }

    private func run(
        _ key: Key,
        _ policy: FetchPolicy,
        _ continuation: AsyncStream<CandleUpdate>.Continuation
    ) async {
        defer {
            continuation.finish()
        }
        if policy != .remoteOnly, let entry = entries[key] {
            let saved = CandleSet(candles: entry.candles, interval: key.interval)
            continuation.yield(.cached(saved, age: entry.receivedAt.duration(to: time.now)))
        }
        do throws(RESTError) {
            let rest = try await service.candles(for: key.symbol, interval: key.interval)
            let merged = CandleMerge.merged(entries[key]?.candles ?? [], with: rest)
            let kept = Array(merged.suffix(Self.maximumCount))
            entries[key] = Entry(candles: kept, receivedAt: time.now)
            continuation.yield(.fresh(CandleSet(candles: kept, interval: key.interval)))
        } catch {
            continuation.yield(.failed(error))
        }
    }

    private struct Key: Hashable {
        let symbol: Symbol
        let interval: CandleInterval
    }

    private struct Entry {
        let candles: [Candle]
        let receivedAt: ContinuousClock.Instant
    }
}
