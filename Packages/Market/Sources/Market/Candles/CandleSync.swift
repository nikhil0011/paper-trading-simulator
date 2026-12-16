import Foundation
import Model

/// Loads the past candles, then keeps them up to date with the live ones.
actor CandleSync {
    nonisolated let candles: AsyncStream<CandleSet>
    private(set) var load: Task<Void, Never>?
    private(set) var latestLoadNumber = 0
    private var retryWait: Task<Void, Never>?
    private let output: AsyncStream<CandleSet>.Continuation
    private(set) var interval: CandleInterval
    private let loader: CandleLoader
    private let sleep: Sleep

    init(
        loader: CandleLoader,
        interval: CandleInterval,
        sleep: @escaping Sleep
    ) {
        self.loader = loader
        self.interval = interval
        self.sleep = sleep
        (candles, output) = AsyncStream.newestOnly()
    }

    /// Queued behind the running load: REST would otherwise join this one to that older request.
    func loadOverREST() {
        latestLoadNumber += 1
        let loadNumber = latestLoadNumber
        let previous = load
        load = Task {
            await previous?.value
            await retryUntilLoadedOrReplaced(loadNumber)
        }
    }

    func stopRetrying() {
        latestLoadNumber += 1
        retryWait?.cancel()
    }

    func reload() {
        retryWait?.cancel()
        loadOverREST()
    }

    func mergeLiveCandle(_ data: Data) async {
        if let set = await loader.add(data, for: .btcUSD, interval: interval) {
            publish(set)
        }
    }

    // Shows what is saved for the interval. The caller then asks for a load.
    func select(_ newInterval: CandleInterval) async {
        interval = newInterval
        // Not queued behind the old load: that one may be waiting to retry.
        stopRetrying()
        load?.cancel()
        load = nil
        if let saved = await loader.saved(for: .btcUSD, interval: newInterval) {
            publish(saved)
        }
    }
}

extension CandleSync {
    // A reply or a live candle can arrive after the user chose another interval.
    private func publish(_ set: CandleSet) {
        if set.interval == interval {
            output.yield(set)
        }
    }

    private func retryUntilLoadedOrReplaced(_ loadNumber: Int) async {
        var failures = 0
        while loadNumber == latestLoadNumber {
            if let set = await fetch() {
                publish(set)
                return
            }
            guard loadNumber == latestLoadNumber else {
                return
            }
            await publishFailureIfNothingSaved()
            await wait(Backoff.standard.delay(forFailures: failures))
            failures += 1
        }
    }

    private func publishFailureIfNothingSaved() async {
        let asked = interval
        if await loader.saved(for: .btcUSD, interval: asked) == nil {
            publish(CandleSet(candles: [], interval: asked, loadFailed: true))
        }
    }

    private func wait(_ delay: Duration) async {
        let sleep = sleep
        let waiting = Task {
            do {
                try await sleep(delay)
            } catch {
                return
            }
        }
        retryWait = waiting
        await waiting.value
    }

    private func fetch() async -> CandleSet? {
        let updates = await loader.updates(for: .btcUSD, interval: interval, policy: .remoteOnly)
        for await update in updates {
            if case .fresh(let set) = update {
                return set
            }
        }
        return nil
    }
}
