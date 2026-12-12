#if DEBUG
    import Market
    import SwiftUI

    struct PriceFeedDebugView: View {
        @State private var model: PriceFeedDebugViewModel

        init(model: PriceFeedDebugViewModel = PriceFeedDebugViewModel()) {
            _model = State(initialValue: model)
        }

        var body: some View {
            VStack(alignment: .leading, spacing: Spacing.l) {
                Text(verbatim: model.address.absoluteString)
                    .font(.caption)
                    .textSelection(.enabled)
                row("State", model.connection)
                row("Messages", String(model.messageCount))
                row("Shape", model.shape)
                Text(verbatim: "Last message")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(verbatim: model.lastMessage)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                Text(verbatim: "Last error")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                TextEditor(text: .constant(model.lastError))
                    .font(.system(.caption, design: .monospaced))
                    .frame(minHeight: 120)
                    .border(.secondary)
                HStack(spacing: Spacing.l) {
                    Button(String("Start")) {
                        Task { await model.onAction(.start) }
                    }
                    .disabled(model.isRunning)
                    Button(String("Stop")) {
                        Task { await model.onAction(.stop) }
                    }
                    .disabled(!model.isRunning)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(Spacing.xl)
        }
    }

    extension PriceFeedDebugView {
        fileprivate func row(_ title: String, _ value: String) -> some View {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: title)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(verbatim: value)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    @MainActor
    @Observable
    final class PriceFeedDebugViewModel {
        var connection = "Not started"
        var messageCount = 0
        var shape = "No message yet"
        var lastMessage = ""
        var lastError = ""
        var isRunning = false
        let address = URL(string: "wss://data-stream.binance.vision/ws/btcusdt@trade")!
        private var feed: PriceFeed?
        private var readers: [Task<Void, Never>] = []

        enum Action {
            case start
            case stop
        }
    }

    extension PriceFeedDebugViewModel {
        func onAction(_ action: Action) async {
            switch action {
            case .start:
                start()
            case .stop:
                await stop()
            }
        }

        private func start() {
            guard !isRunning else {
                return
            }
            isRunning = true
            messageCount = 0
            lastMessage = ""
            lastError = ""
            shape = "No message yet"
            let address = address
            let report: @Sendable (String) -> Void = { [weak self] text in
                Task { @MainActor in
                    self?.lastError = text
                }
            }
            let feed = PriceFeed {
                RecordingSocket(base: URLSessionPriceSocket(url: address), report: report)
            }
            self.feed = feed
            readers = [
                Task {
                    for await state in feed.states {
                        connection = state.debugText
                    }
                },
                Task {
                    for await message in feed.messages {
                        messageCount += 1
                        lastMessage = String(
                            String(decoding: message.data, as: UTF8.self).prefix(120)
                        )
                        shape = TradeShape.check(message.data)
                    }
                },
            ]
            Task {
                await feed.start()
            }
        }

        private func stop() async {
            readers.forEach { $0.cancel() }
            readers = []
            await feed?.stop()
            feed = nil
            isRunning = false
            connection = "Stopped"
        }
    }

    extension ConnectionState {
        fileprivate var debugText: String {
            switch self {
            case .connecting: "Connecting"
            case .connected: "Connected"
            case .reconnecting(let attempt): "Reconnecting, attempt \(attempt)"
            case .failed: "Failed"
            }
        }
    }

    private struct RecordingSocket: PriceSocket {
        let base: URLSessionPriceSocket
        let report: @Sendable (String) -> Void

        func connect() async throws(PriceSocketError) {
            do {
                try await base.connect()
            } catch {
                report("connect: \(error)")
                throw error
            }
        }

        func messages() -> AsyncThrowingStream<Data, any Error> {
            let (stream, continuation) = AsyncThrowingStream.makeStream(of: Data.self)
            let relay = Task {
                do {
                    for try await message in base.messages() {
                        continuation.yield(message)
                    }
                    continuation.finish()
                } catch {
                    report("read: \(error)")
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                relay.cancel()
            }
            return stream
        }

        func close() async {
            base.close()
        }
    }

    private struct TradeMessage: Decodable {
        let eventType: String
        let eventTime: Int
        let symbol: String
        let tradeID: Int
        let price: String
        let quantity: String
        let tradeTime: Int
        let buyerIsMaker: Bool
        let ignore: Bool

        enum CodingKeys: String, CodingKey {
            case eventType = "e"
            case eventTime = "E"
            case symbol = "s"
            case tradeID = "t"
            case price = "p"
            case quantity = "q"
            case tradeTime = "T"
            case buyerIsMaker = "m"
            case ignore = "M"
        }
    }

    private enum TradeShape {
        static let expectedKeys: Set<String> = ["e", "E", "s", "t", "p", "q", "T", "m", "M"]

        static func check(_ data: Data) -> String {
            guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                return "Not a JSON object"
            }
            let keys = Set(object.keys)
            let missing = expectedKeys.subtracting(keys).sorted()
            let extra = keys.subtracting(expectedKeys).sorted()
            guard missing.isEmpty, extra.isEmpty else {
                return "Mismatch. Missing: \(missing). Extra: \(extra)"
            }
            do {
                let trade = try JSONDecoder().decode(TradeMessage.self, from: data)
                guard let price = Decimal(string: trade.price), price > 0 else {
                    return "Mismatch. Price is not a positive Decimal"
                }
                guard trade.symbol == "BTCUSDT" else {
                    return "Mismatch. Symbol is not BTCUSDT"
                }
                return "Matches"
            } catch {
                return "Mismatch. Decode failed: \(error)"
            }
        }
    }

    #Preview {
        PriceFeedDebugView()
    }
#endif
