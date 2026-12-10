import Factory
import FactoryTesting
import Testing

// Guards the rule in CLAUDE.md: a suite that touches the container carries
// `.container`. The service below exists only for this test.
private protocol Greeter: Sendable {
    var text: String { get }
}

private struct FixedGreeter: Greeter {
    let text: String
}

extension Container {
    fileprivate var greeter: Factory<any Greeter> {
        self { FixedGreeter(text: "default") }.singleton
    }
}

@Suite(.container)
struct ContainerIsolationTests {
    @Test(arguments: 1...20)
    func overrideIsSeenOnlyByTheTestThatMadeIt(n: Int) async throws {
        Container.shared.greeter.register { FixedGreeter(text: "test-\(n)") }
        try await Task.sleep(for: .milliseconds(5))

        #expect(Container.shared.greeter().text == "test-\(n)")
    }

    @Test func eachTestStartsFromTheDefaultRegistration() {
        #expect(Container.shared.greeter().text == "default")
    }
}
