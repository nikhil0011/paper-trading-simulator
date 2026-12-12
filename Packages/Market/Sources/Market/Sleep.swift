typealias Sleep = @Sendable (Duration) async throws -> Void

let taskSleep: Sleep = {
    try await Task.sleep(for: $0)
}
