import Foundation
import Model

actor PriceTracker {
    nonisolated let states: AsyncStream<PriceState>
    private(set) var rejectedCount = 0
    private var state = PriceState.noPrice {
        didSet {
            if state != oldValue {
                output.yield(state)
            }
        }
    }
    private var validator = PriceValidator()
    private var staleTimer: Task<Void, Never>?
    private let output: AsyncStream<PriceState>.Continuation
    private let stalePriceRule: StalePriceRule
    private let sleep: @Sendable (Duration) async throws -> Void
    private let logger = makeLogger(category: "Market")

    init(
        time: any TimeProvider = ContinuousTimeProvider(),
        sleep: @escaping @Sendable (Duration) async throws -> Void = {
            try await Task.sleep(for: $0)
        }
    ) {
        stalePriceRule = StalePriceRule(time: time)
        self.sleep = sleep
        // Each state is complete, so a slow listener only needs the newest.
        (states, output) = AsyncStream.makeStream(
            of: PriceState.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        output.yield(state)
    }

    func receive(_ message: SocketFeed.ReceivedMessage) {
        do throws(PriceValidator.Rejection) {
            let price = try validator.price(from: message.data)
            update(to: PriceSnapshot(price: price, receivedAt: message.receivedAt))
        } catch {
            rejectedCount += 1
            logger.debug("price dropped: \(String(describing: error), privacy: .public)")
        }
    }

    func freshPrice() -> PriceSnapshot? {
        guard
            case .fresh(let price) = state,
            !stalePriceRule.isStale(price)
        else {
            return nil
        }
        return price
    }

    func markDisconnected() {
        validator.forgetLastPrice()
        if case .fresh(let price) = state {
            state = .stale(price)
        }
    }
}

extension PriceTracker {
    private func update(to price: PriceSnapshot) {
        staleTimer?.cancel()
        guard !stalePriceRule.isStale(price) else {
            state = .stale(price)
            return
        }
        state = .fresh(price)
        staleTimer = Task {
            try? await sleep(stalePriceRule.timeUntilStale(for: price))
            if !Task.isCancelled {
                state = .stale(price)
            }
        }
    }
}
