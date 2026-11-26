import SwiftUI
import AppKit
import Combine

/// Live label in the macOS menu bar: crescent + countdown.
///
/// The countdown gets a fixed-width slot. Without it the status item changes
/// width whenever the text does (`20:00` → `3:00`, `10:00` → `9:59`), and the
/// system's hover highlight is left lagging behind the new frame. A stable
/// width keeps the highlight, tooltip and hit area consistent.
struct MenuBarLabel: View {
    @ObservedObject var coordinator: AppCoordinator

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "moon.stars.fill")
            if coordinator.scheduler.phase != .idle {
                Text(coordinator.scheduler.countdownText)
                    .monospacedDigit()
                    .frame(width: countdownWidth, alignment: .trailing)
            }
        }
        .padding(.horizontal, 4)
        .fixedSize()
        .accessibilityLabel("Zikr Break")
        .accessibilityValue(coordinator.scheduler.statusLine)
    }

    /// Enough room for the longest value the current settings can produce,
    /// plus breathing room so the digits are not tight against the crescent.
    private var countdownWidth: CGFloat {
        let longest = max(coordinator.settings.workDuration, coordinator.settings.breakDuration)
        return longest >= 3600 ? 60 : 46
    }
}

/// Menu shown when the status item is clicked.
///
/// The menu deliberately does **not** observe the scheduler's per-second
/// publications: rebuilding a native menu while it is open resets the hover
/// highlight. Values are captured when the menu appears and refreshed only on
/// real phase changes; the live countdown stays in the menu bar label.
struct MenuContent: View {
    let coordinator: AppCoordinator

    @State private var phase: BreakScheduler.Phase = .idle
    @State private var statusLine = ""

    var body: some View {
        Group {
            Text(statusLine)

            Divider()

            switch phase {
            case .idle:
                Button("Start session") { coordinator.scheduler.startSession() }
            case .working:
                Button("Pause") { coordinator.scheduler.pauseWork() }
            case .pausedWork:
                Button("Resume") { coordinator.scheduler.resumeWork() }
            case .onBreak:
                Button("End break") { coordinator.endBreak() }
            }

            if phase != .onBreak {
                Button("Open break now") { coordinator.openBreakNow() }
            }

            if phase != .idle {
                Button("Stop session") { coordinator.scheduler.stopSession() }
            }

            Divider()

            Button("Settings…") { coordinator.openSettings() }

            Button("Quit Zikr Break") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .onAppear(perform: refreshSnapshot)
        .onReceive(coordinator.scheduler.$phase.removeDuplicates()) { newPhase in
            phase = newPhase
            statusLine = coordinator.scheduler.statusLine
        }
    }

    private func refreshSnapshot() {
        phase = coordinator.scheduler.phase
        statusLine = coordinator.scheduler.statusLine
    }
}
