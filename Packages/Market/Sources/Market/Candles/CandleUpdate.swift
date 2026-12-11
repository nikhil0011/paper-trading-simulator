public enum CandleUpdate: Equatable, Sendable {
    case cached(CandleSet, age: Duration)
    case fresh(CandleSet)
    case failed(RESTError)
}
