import Foundation
import Combine

/// Events emitted by the scheduler, consumed by the app coordinator.
enum SchedulerEvent: Sendable, Equatable {
    case breakStarted
    case breakEnded(autoClosed: Bool)
}

/// Deadline-based work/break cycle.
///
/// Design notes:
/// - The countdown is computed from a wall-clock `deadline`, not accumulated
///   ticks, so system sleep / clock changes degrade gracefully.
/// - The ticker task merely re-evaluates the current state (`advance`).
/// - All transitions are pure methods so they can be tested without running
///   the ticker.
@MainActor
final class BreakScheduler: ObservableObject {

    enum Phase: Equatable {
        case idle
        case working
        case pausedWork
        case onBreak
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var nextBreakAt: Date?

    /// Set by the coordinator; keeps the scheduler UI-agnostic.
    var onEvent: (@MainActor (SchedulerEvent) -> Void)?

    private let settings: AppSettings
    private let clock: any Clock
    private var deadline: Date?
    private var ticker: Task<Void, Never>?

    init(settings: AppSettings, clock: any Clock = SystemClock()) {
        self.settings = settings
        self.clock = clock
    }

    deinit {
        ticker?.cancel()
    }

    // MARK: - Introspection

    /// "18:32" style label for the menu bar.
    var countdownText: String {
        Self.format(seconds: remaining)
    }

    var statusLine: String {
        switch phase {
        case .idle: return "Session stopped"
        case .working: return "Next break in \(countdownText)"
        case .pausedWork: return "Paused · \(countdownText) left"
        case .onBreak: return "On break · \(countdownText)"
        }
    }

    static func format(seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    // MARK: - Transitions

    /// Begin (or restart) the working phase with a full interval.
    func startSession() {
        guard phase == .idle else {
            // Already running: treat as a restart of the work interval.
            beginWork()
            return
        }
        beginWork()
        startTickingIfNeeded()
    }

    func stopSession() {
        ticker?.cancel()
        ticker = nil
        deadline = nil
        nextBreakAt = nil
        remaining = 0
        phase = .idle
    }

    func pauseWork() {
        guard phase == .working, let deadline else { return }
        remaining = max(0, deadline.timeIntervalSince(clock.now()))
        nextBreakAt = nil
        phase = .pausedWork
    }

    func resumeWork() {
        guard phase == .pausedWork else { return }
        deadline = clock.now().addingTimeInterval(remaining)
        nextBreakAt = deadline
        phase = .working
    }

    /// Skip the remaining work time and start the break now.
    func startBreakNow() {
        guard phase == .working || phase == .pausedWork else { return }
        beginBreak()
        startTickingIfNeeded()
    }

    /// End the break early (user action) and go back to work.
    func endBreakEarly() {
        guard phase == .onBreak else { return }
        finishBreak(autoClosed: false)
    }

    /// Re-evaluate the current deadline. Called by the ticker and on wake.
    ///
    /// Exposed non-privately for tests.
    func advance(to now: Date? = nil) {
        let now = now ?? clock.now()

        switch phase {
        case .idle, .pausedWork:
            break

        case .working:
            guard let deadline else { return }
            let rem = deadline.timeIntervalSince(now)
            remaining = max(0, rem)
            if rem <= 0 {
                beginBreak()
                startTickingIfNeeded()
            }

        case .onBreak:
            guard let deadline else { return }
            let rem = deadline.timeIntervalSince(now)
            remaining = max(0, rem)
            if rem <= 0 {
                if settings.autoCloseBreaks {
                    finishBreak(autoClosed: true)
                } else {
                    // Window stays open at 0:00 until dismissed manually.
                    remaining = 0
                }
            }
        }
    }

    /// Force an immediate re-evaluation (e.g. after system wake).
    func handleSystemWake() {
        advance()
    }

    // MARK: - Internals

    private func beginWork() {
        remaining = settings.workDuration
        deadline = clock.now().addingTimeInterval(remaining)
        nextBreakAt = deadline
        phase = .working
    }

    private func beginBreak() {
        remaining = settings.breakDuration
        deadline = clock.now().addingTimeInterval(remaining)
        nextBreakAt = nil
        phase = .onBreak
        onEvent?(.breakStarted)
    }

    private func finishBreak(autoClosed: Bool) {
        onEvent?(.breakEnded(autoClosed: autoClosed))
        beginWork()
        startTickingIfNeeded()
    }

    private func startTickingIfNeeded() {
        guard ticker == nil else { return }
        ticker = Task { [weak self] in
            while let self, !Task.isCancelled {
                self.advance()
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }
}