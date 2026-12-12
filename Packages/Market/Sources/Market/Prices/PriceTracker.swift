import Foundation
import Model

actor PriceTracker {
    nonisolated let states: AsyncStream<PriceState>
    private(set) var latest: PriceSnapshot?
    private(set) var droppedCount = 0
    private var validator = PriceValidator()
    private var published = PriceState.noPrice
    private var watcher: Task<Void, Never>?
    private var isDisconnected = false
    private let output: AsyncStream<PriceState>.Continuation
    private let time: any TimeProvider
    private let rule: StalePriceRule
    private let pause: @Sendable (Duration) async throws -> Void

    var isStale: Bool {
        guard
            let latest,
            !isDisconnected
        else {
            return true
        }
        return rule.isStale(latest)
    }

    init(
        time: any TimeProvider = ContinuousTimeProvider(),
        pause: @escaping @Sendable (Duration) async throws -> Void = {
            try await Task.sleep(for: $0)
        }
    ) {
        self.time = time
        self.pause = pause
        rule = StalePriceRule(time: time)
        // Each state is complete, so a slow listener only needs the newest.
        (states, output) = AsyncStream.makeStream(
            of: PriceState.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        output.yield(published)
    }

    /// The next price gets no jump check: the market may have moved far while we were away.
    func connectionLost() {
        validator = PriceValidator()
        isDisconnected = true
        if let latest {
            publish(.stale(latest))
        }
    }

    func freshPrice() -> PriceSnapshot? {
        isStale ? nil : latest
    }

    func receive(_ message: SocketFeed.ReceivedMessage) {
        do {
            let tick = try validator.validate(message.data, receivedAt: message.receivedAt)
            let snapshot = PriceSnapshot(price: tick.price, receivedAt: tick.receivedAt)
            latest = snapshot
            isDisconnected = false
            publish(rule.isStale(snapshot) ? .stale(snapshot) : .fresh(snapshot))
            startWatching()
        } catch {
            droppedCount += 1
        }
    }

    private func startWatching() {
        guard watcher == nil else {
            return
        }
        watcher = Task {
            await watch()
        }
    }

    // One timer for the whole stream: a newer price only makes it sleep again.
    private func watch() async {
        defer {
            watcher = nil
        }
        while let latest, !rule.isStale(latest) {
            do {
                // The extra millisecond passes the limit, which is itself still fresh.
                try await pause(rule.timeLeft(for: latest) + .milliseconds(1))
            } catch {
                return
            }
        }
        if let latest {
            publish(.stale(latest))
        }
    }

    private func publish(_ new: PriceState) {
        guard published != new else {
            return
        }
        published = new
        output.yield(new)
    }
}
