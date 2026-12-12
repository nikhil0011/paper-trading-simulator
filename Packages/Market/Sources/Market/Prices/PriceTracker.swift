import Foundation
import Model

actor PriceTracker {
    private static let logger = makeLogger(category: "Market")
    nonisolated let states: AsyncStream<PriceState>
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

    init(
        time: any TimeProvider = ContinuousTimeProvider(),
        sleep: @escaping @Sendable (Duration) async throws -> Void = {
            try await Task.sleep(for: $0)
        }
    ) {
        stalePriceRule = StalePriceRule(time: time)
        self.sleep = sleep
        (states, output) = AsyncStream.makeStream(
            of: PriceState.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        output.yield(state)
    }

    func receive(_ message: SocketFeed.ReceivedMessage) {
        do throws(PriceValidator.Rejection) {
            let price = try validator.price(from: message.data)
            show(PriceSnapshot(price: price, receivedAt: message.receivedAt))
        } catch {
            Self.logger.debug("price dropped: \(String(describing: error), privacy: .public)")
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
    private func show(_ price: PriceSnapshot) {
        staleTimer?.cancel()
        state = stalePriceRule.isStale(price) ? .stale(price) : .fresh(price)
        staleTimer = Task {
            try? await sleep(stalePriceRule.timeUntilStale(for: price))
            if !Task.isCancelled {
                state = .stale(price)
            }
        }
    }
}
