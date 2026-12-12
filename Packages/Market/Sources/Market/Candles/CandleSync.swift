import Foundation
import Model

/// Loads the past candles, then keeps them up to date with the live ones.
actor CandleSync {
    nonisolated let candles: AsyncStream<CandleSet>
    private(set) var load: Task<Void, Never>?
    private(set) var latestLoadNumber = 0
    private let output: AsyncStream<CandleSet>.Continuation
    private let loader: CandleLoader
    private let interval: CandleInterval
    private let pauseBeforeRetry: @Sendable (Duration) async throws -> Void

    init(
        loader: CandleLoader,
        interval: CandleInterval,
        pauseBeforeRetry: @escaping @Sendable (Duration) async throws -> Void
    ) {
        self.loader = loader
        self.interval = interval
        self.pauseBeforeRetry = pauseBeforeRetry
        // Each set is complete, so a slow reader only needs the newest.
        (candles, output) = AsyncStream.makeStream(
            of: CandleSet.self,
            bufferingPolicy: .bufferingNewest(1)
        )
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
    }

    func mergeLiveCandle(_ data: Data) async {
        if let set = await loader.add(data, for: .btcUSD, interval: interval) {
            output.yield(set)
        }
    }
}

extension CandleSync {
    private func retryUntilLoadedOrReplaced(_ loadNumber: Int) async {
        var failures = 0
        while loadNumber == latestLoadNumber {
            if let set = await fetch() {
                output.yield(set)
                return
            }
            try? await pauseBeforeRetry(Backoff.standard.delay(forFailures: failures))
            failures += 1
        }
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
