extension AsyncStream {
    static func newestOnly() -> (stream: AsyncStream, continuation: Continuation) {
        makeStream(of: Element.self, bufferingPolicy: .bufferingNewest(1))
    }
}
