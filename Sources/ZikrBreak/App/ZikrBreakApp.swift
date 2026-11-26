import SwiftUI

struct ZikrBreakApp: App {

    @StateObject private var coordinator: AppCoordinator

    init() {
        let demo = CommandLine.arguments.contains("--demo") ? DemoOverrides.demo : nil
        _coordinator = StateObject(wrappedValue: AppCoordinator(demo: demo))
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContent(coordinator: coordinator)
                .task { coordinator.start() }
        } label: {
            MenuBarLabel(coordinator: coordinator)
                .task { coordinator.start() }
        }
        .menuBarExtraStyle(.menu)
    }
}