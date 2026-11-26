import Foundation
import Combine

/// Demo/test overrides for scheduler durations (used by `--demo`).
struct DemoOverrides: Sendable {
    var workSeconds: Double
    var breakSeconds: Double
    var autoStart: Bool

    static let demo = DemoOverrides(workSeconds: 6, breakSeconds: 15, autoStart: true)
}

/// User-facing settings, persisted in `UserDefaults`.
///
/// Kept deliberately small and dependency-free so the scheduler and views
/// can be tested without a running app.
@MainActor
final class AppSettings: ObservableObject {

    enum Keys {
        static let workMinutes = "zikr.workMinutes"
        static let breakMinutes = "zikr.breakMinutes"
        static let autoCloseBreaks = "zikr.autoCloseBreaks"
        static let playSound = "zikr.playSound"
        static let showEnglish = "zikr.showEnglish"
        static let startAtLaunch = "zikr.startAtLaunch"
    }

    private let defaults: UserDefaults
    private let demo: DemoOverrides?

    /// Minutes of work before a break. Default 20.
    @Published var workMinutes: Double {
        didSet {
            defaults.set(workMinutes, forKey: Keys.workMinutes)
            objectWillChange.send()
        }
    }

    /// Minutes of break. Default 3.
    @Published var breakMinutes: Double {
        didSet {
            defaults.set(breakMinutes, forKey: Keys.breakMinutes)
            objectWillChange.send()
        }
    }

    /// Close the break window automatically when break time is over. Default on.
    @Published var autoCloseBreaks: Bool {
        didSet { defaults.set(autoCloseBreaks, forKey: Keys.autoCloseBreaks) }
    }

    /// Play a gentle chime when a break starts. Default on.
    @Published var playSound: Bool {
        didSet { defaults.set(playSound, forKey: Keys.playSound) }
    }

    /// Show English alongside Bangla on cards. Default on.
    @Published var showEnglish: Bool {
        didSet { defaults.set(showEnglish, forKey: Keys.showEnglish) }
    }

    /// Start the work cycle automatically at launch. Default on.
    @Published var startAtLaunch: Bool {
        didSet { defaults.set(startAtLaunch, forKey: Keys.startAtLaunch) }
    }

    init(defaults: UserDefaults = .standard, demo: DemoOverrides? = nil) {
        self.defaults = defaults
        self.demo = demo

        let storedWork = defaults.double(forKey: Keys.workMinutes)
        let storedBreak = defaults.double(forKey: Keys.breakMinutes)

        self.workMinutes = storedWork > 0 ? storedWork.clamped(to: 1...120) : 20
        self.breakMinutes = storedBreak > 0 ? storedBreak.clamped(to: 1...30) : 3

        if defaults.object(forKey: Keys.autoCloseBreaks) == nil {
            defaults.set(true, forKey: Keys.autoCloseBreaks)
        }
        if defaults.object(forKey: Keys.playSound) == nil {
            defaults.set(true, forKey: Keys.playSound)
        }
        if defaults.object(forKey: Keys.showEnglish) == nil {
            defaults.set(true, forKey: Keys.showEnglish)
        }
        if defaults.object(forKey: Keys.startAtLaunch) == nil {
            defaults.set(true, forKey: Keys.startAtLaunch)
        }

        self.autoCloseBreaks = defaults.bool(forKey: Keys.autoCloseBreaks)
        self.playSound = defaults.bool(forKey: Keys.playSound)
        self.showEnglish = defaults.bool(forKey: Keys.showEnglish)
        self.startAtLaunch = defaults.bool(forKey: Keys.startAtLaunch)
    }

    var workDuration: TimeInterval {
        if let demo { return demo.workSeconds }
        return workMinutes * 60
    }

    var breakDuration: TimeInterval {
        if let demo { return demo.breakSeconds }
        return breakMinutes * 60
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}