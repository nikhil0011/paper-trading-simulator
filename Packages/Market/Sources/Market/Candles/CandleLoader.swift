import Foundation
import Model

/// Keeps the last good candles in memory, so a failed load never empties the chart.
public actor CandleLoader {
    private static let maximumCount = 500
    private var entries: [Key: Entry] = [:]
    private let service: CandleService
    private let time: any TimeProvider
    private let logger = makeLogger(category: .market)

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

    func saved(for symbol: Symbol, interval: CandleInterval) -> CandleSet? {
        entries[Key(symbol: symbol, interval: interval)].map {
            CandleSet(candles: $0.candles, interval: interval)
        }
    }

    /// The saved candles with a live one merged in, or `nil` if it changes nothing.
    func add(_ data: Data, for symbol: Symbol, interval: CandleInterval) -> CandleSet? {
        let key = Key(symbol: symbol, interval: interval)
        // Without history there is nothing to add to; the REST load comes first.
        guard let entry = entries[key] else {
            return nil
        }
        do throws(RESTError) {
            let candle = try CandleDecoder.liveCandle(
                from: data,
                symbol: symbol,
                interval: interval
            )
            let kept = keep(CandleMerge.merged(entry.candles, with: [candle]))
            entries[key] = Entry(candles: kept, receivedAt: entry.receivedAt)
            return CandleSet(candles: kept, interval: interval)
        } catch {
            logger.debug("live candle dropped")
            return nil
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

extension CandleLoader {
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
            let kept = keep(merged)
            entries[key] = Entry(candles: kept, receivedAt: time.now)
            continuation.yield(.fresh(CandleSet(candles: kept, interval: key.interval)))
        } catch {
            continuation.yield(.failed(error))
        }
    }

    private func keep(_ candles: [Candle]) -> [Candle] {
        Array(candles.suffix(Self.maximumCount))
    }
}
