import Foundation
import Model

/// Keeps the last good candles in memory, so a failed load never empties the chart.
public actor CandleLoader {
    private static let maximumCount = 500
    private var entries: [Key: Entry] = [:]
    private let service: CandleService
    private let time: any TimeProvider
    private let logger = makeLogger(category: "Market")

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

    /// The saved candles again after each live one. Ends when `messages` ends.
    public func liveUpdates(
        for symbol: Symbol,
        interval: CandleInterval,
        from messages: AsyncStream<PriceFeed.ReceivedMessage>
    ) -> AsyncStream<CandleSet> {
        // Each set is complete, so a slow reader only needs the newest.
        let (stream, continuation) = AsyncStream.makeStream(
            of: CandleSet.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        let key = Key(symbol: symbol, interval: interval)
        let work = Task {
            for await message in messages {
                apply(message.data, to: key, continuation)
            }
            continuation.finish()
        }
        continuation.onTermination = { _ in work.cancel() }
        return stream
    }

    private func apply(
        _ data: Data,
        to key: Key,
        _ continuation: AsyncStream<CandleSet>.Continuation
    ) {
        // Without history there is nothing to add to; the REST load comes first.
        guard let entry = entries[key] else {
            return
        }
        do throws(RESTError) {
            let candle = try CandleDecoder.liveCandle(
                from: data,
                symbol: key.symbol,
                interval: key.interval
            )
            let kept = keep(CandleMerge.merged(entry.candles, with: [candle]))
            entries[key] = Entry(candles: kept, receivedAt: entry.receivedAt)
            continuation.yield(CandleSet(candles: kept, interval: key.interval))
        } catch {
            logger.debug("live candle dropped")
        }
    }

    private func keep(_ candles: [Candle]) -> [Candle] {
        Array(candles.suffix(Self.maximumCount))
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
            let kept = keep(merged)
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
