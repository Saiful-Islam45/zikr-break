import Foundation
import AppKit
import Combine

/// Owns "launch at login" for this ad-hoc-signed build.
///
/// `SMAppService.mainApp` returns success for ad-hoc signatures but macOS's
/// BackgroundTaskManagement daemon silently refuses to persist the record, so
/// the app would never actually relaunch. A per-user LaunchAgent is the
/// supported fallback that works without a Developer ID.
///
/// The plist is rewritten on every launch while enabled, so moving the app to
/// `/Applications` (or anywhere else) updates the executable path.
@MainActor
final class LoginItemManager: ObservableObject {

    private enum Keys {
        static let attemptedDefault = "zikr.launchAtLogin.defaultAttempted"
    }

    @Published private(set) var isEnabled: Bool
    @Published private(set) var lastError: String?

    private let defaults: UserDefaults
    private let plistURL: URL
    private let label = "com.zikrbreak.app"

    init(defaults: UserDefaults = .standard, agentsDirectory: URL? = nil) {
        self.defaults = defaults

        let agents = agentsDirectory ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
        self.plistURL = agents.appendingPathComponent("com.zikrbreak.app.plist")
        self.isEnabled = FileManager.default.fileExists(atPath: plistURL.path)
    }

    /// First launch from an Applications folder turns the login item on by
    /// default. Later launches respect the user's choice (or System Settings).
    func applyDefaultIfNeeded() {
        if isEnabled {
            // Keep the recorded executable path current if the app moved.
            writePlist()
        }

        guard !defaults.bool(forKey: Keys.attemptedDefault) else { return }
        guard isInApplicationsFolder else { return }

        defaults.set(true, forKey: Keys.attemptedDefault)
        setEnabled(true)
    }

    func setEnabled(_ enabled: Bool) {
        lastError = nil

        if enabled {
            writePlist()
        } else {
            do {
                if FileManager.default.fileExists(atPath: plistURL.path) {
                    try FileManager.default.removeItem(at: plistURL)
                }
                isEnabled = false
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    var statusDetail: String {
        if isEnabled {
            return "কম্পিউটার চালু হলে Zikr Break নিজে চালু হবে"
        }
        if !isInApplicationsFolder {
            return "অ্যাপটি Applications ফোল্ডারে রাখলে এই সুবিধা পাওয়া যাবে"
        }
        return "কম্পিউটার চালু হলে Zikr Break নিজে চালু হবে না"
    }

    /// Re-read the plist after returning from System Settings or when the
    /// Settings window reopens.
    func refresh() {
        isEnabled = FileManager.default.fileExists(atPath: plistURL.path)
    }

    func openSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: - Private

    private var isInApplicationsFolder: Bool {
        let path = Bundle.main.bundlePath
        return path.hasPrefix("/Applications/")
            || path.hasPrefix(NSHomeDirectory() + "/Applications/")
    }

    private func writePlist() {
        guard let executable = Bundle.main.executablePath else {
            lastError = "অ্যাপের অবস্থান পাওয়া যায়নি"
            isEnabled = false
            return
        }

        let contents: [String: Any] = [
            "Label": label,
            "ProgramArguments": [executable],
            "RunAtLoad": true,
            "KeepAlive": false,
            "ProcessType": "Interactive",
            "LimitLoadToSessionType": "Aqua",
        ]

        do {
            let data = try PropertyListSerialization.data(
                fromPropertyList: contents,
                format: .xml,
                options: 0
            )
            try FileManager.default.createDirectory(
                at: plistURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: plistURL, options: .atomic)
            isEnabled = true
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            isEnabled = false
        }
    }
}
