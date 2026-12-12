import Foundation

struct Broadcast<Element: Sendable> {
    private var latest: Element?
    private var outputs: [AsyncStream<Element>.Continuation] = []

    mutating func stream() -> AsyncStream<Element> {
        let (stream, output) = AsyncStream.makeStream(
            of: Element.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        if let latest {
            output.yield(latest)
        }
        outputs.append(output)
        return stream
    }

    mutating func send(_ value: Element) {
        latest = value
        outputs.removeAll {
            if case .terminated = $0.yield(value) {
                true
            } else {
                false
            }
        }
    }
}
