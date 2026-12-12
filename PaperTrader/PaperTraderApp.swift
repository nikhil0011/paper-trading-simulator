import Factory
import SwiftUI

@main
struct PaperTraderApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @Injected(\.marketRepository) private var market

    var body: some Scene {
        WindowGroup {
            Text("Paper Trader")
                .task(id: scenePhase) {
                    await follow(scenePhase)
                }
        }
    }
}

extension PaperTraderApp {
    // Tests run inside the app, and must not open a real connection.
    private func follow(_ phase: ScenePhase) async {
        guard !FactoryContext.current.isTest else {
            return
        }
        switch phase {
        case .active:
            await market.resume()
        case .background:
            await market.pause()
        default:
            break
        }
    }
}
