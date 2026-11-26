import Foundation
import AppKit
import Combine

/// Composition root: owns services, wires scheduler events to the break
/// window, and exposes user actions to the menu bar and views.
@MainActor
final class AppCoordinator: ObservableObject {

    let settings: AppSettings
    let scheduler: BreakScheduler
    let content: ContentRepository
    let zikrSession: ZikrSession
    let loginItem: LoginItemManager

    @Published private(set) var currentCard: WisdomCard?

    private let breakWindow = BreakWindowController()
    private let settingsWindow = SettingsWindowController()
    private var cancellables = Set<AnyCancellable>()
    private var wakeObserver: NSObjectProtocol?
    private var powerOffObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var isShuttingDown = false
    private var hasStarted = false

    init(demo: DemoOverrides? = nil) {
        self.settings = AppSettings(demo: demo)
        self.scheduler = BreakScheduler(settings: settings)
        self.content = ContentRepository()
        self.zikrSession = ZikrSession()
        self.loginItem = LoginItemManager()

        // Re-render views that observe the coordinator when a child changes.
        for publisher in [
            settings.objectWillChange.eraseToAnyPublisher(),
            scheduler.objectWillChange.eraseToAnyPublisher(),
            content.objectWillChange.eraseToAnyPublisher(),
            zikrSession.objectWillChange.eraseToAnyPublisher(),
            loginItem.objectWillChange.eraseToAnyPublisher(),
        ] {
            publisher
                .sink { [weak self] _ in self?.objectWillChange.send() }
                .store(in: &cancellables)
        }

        scheduler.onEvent = { [weak self] event in
            self?.handle(event)
        }

        observeSystemWake()
        observeShutdown()

        Task { await content.bootstrap() }
    }

    // The coordinator lives for the lifetime of the app process, so the wake
    // observer intentionally is not removed in deinit (nonisolated deinit
    // cannot touch the non-Sendable token).

    // MARK: - Lifecycle

    /// Called once after launch.
    func start() {
        guard !hasStarted else { return }
        hasStarted = true

        NSApp.setActivationPolicy(.accessory)
        loginItem.applyDefaultIfNeeded()
        log("login item · \(loginItem.isEnabled ? "enabled" : "off")")

        let args = CommandLine.arguments

        #if DEBUG
        if let index = args.firstIndex(of: "--quit-after") {
            let raw = args.indices.contains(index + 1) ? Double(args[index + 1]) : nil
            let seconds = max(0.2, raw ?? 2)
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                NSApp.terminate(nil)
            }
        }
        #endif
        if args.contains("--show-break") {
            log("started · immediate break (--show-break)")
            scheduler.startSession()
            scheduler.startBreakNow()
            return
        }

        if args.contains("--show-settings") {
            log("started · settings window (--show-settings)")
            openSettings()
            return
        }

        if args.contains("--open-break") {
            log("started · open break from idle (--open-break)")
            openBreakNow()
            return
        }

        if settings.startAtLaunch || demoMode {
            scheduler.startSession()
            log("started · work=\(Int(settings.workDuration))s break=\(Int(settings.breakDuration))s")
        }
    }

    private var demoMode: Bool {
        CommandLine.arguments.contains("--demo")
    }

    // MARK: - Scheduler events

    private func handle(_ event: SchedulerEvent) {
        switch event {
        case .breakStarted:
            presentBreak()
        case .breakEnded(let autoClosed):
            log("break ended · autoClosed=\(autoClosed)")
            breakWindow.close()
        }
    }

    private func presentBreak() {
        zikrSession.beginBreak()
        currentCard = content.nextCard()

        log("break started · card=\(currentCard?.id ?? "none") · pool=\(content.count)")

        if settings.playSound {
            NSSound(named: "Glass")?.play()
        }

        breakWindow.show(
            rootView: BreakView(
                scheduler: scheduler,
                settings: settings,
                zikrSession: zikrSession,
                card: currentCard,
                onEndBreak: { [weak self] in self?.endBreak() }
            ),
            onSpace: { [weak self] in
                guard let self, self.scheduler.phase == .onBreak else { return }
                self.zikrSession.tap()
                if self.settings.playSound {
                    NSSound(named: "Tink")?.play()
                }
                #if DEBUG
                self.log("space tap · count=\(self.zikrSession.count)")
                #endif
            }
        )

        Task { await content.refreshIfNeeded() }
    }

    // MARK: - Logging

    /// Unbuffered stderr logging, so `--demo` runs are inspectable when stdout
    /// is redirected to a file.
    private func log(_ message: String) {
        FileHandle.standardError.write(Data("[ZikrBreak] \(message)\n".utf8))
    }

    // MARK: - User actions

    func endBreak() {
        guard scheduler.phase == .onBreak else {
            breakWindow.close()
            return
        }
        scheduler.endBreakEarly()   // emits .breakEnded → window closes
    }

    func openSettings() {
        settingsWindow.show(
            rootView: SettingsView(
                settings: settings,
                content: content,
                loginItem: loginItem,
                onOpenBreak: { [weak self] in self?.openBreakNow() }
            )
        )
    }

    /// Open the break card immediately, even when no session is running.
    /// If the app was idle, a work session starts so the cycle continues after
    /// the break; an already-open break is left alone.
    func openBreakNow() {
        guard scheduler.phase != .onBreak else { return }
        if scheduler.phase == .idle {
            scheduler.startSession()
        }
        scheduler.startBreakNow()
    }

    // MARK: - System wake & shutdown

    private func observeSystemWake() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.scheduler.handleSystemWake()
            }
        }
    }

    /// Stop the timer and close every window before the Mac powers off or the
    /// app terminates. `willPowerOff` covers shutdown/restart; `willTerminate`
    /// covers Cmd-Q and logout. Both handlers are idempotent.
    private func observeShutdown() {
        powerOffObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willPowerOffNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.prepareForTermination()
            }
        }

        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // `willTerminate` is synchronous: the process exits as soon as the
            // notification returns, so cleanup must not be deferred to a Task.
            MainActor.assumeIsolated {
                self?.prepareForTermination()
            }
        }
    }

    private func prepareForTermination() {
        guard !isShuttingDown else { return }
        isShuttingDown = true
        scheduler.stopSession()
        breakWindow.close()
        settingsWindow.close()
        log("terminating · timer stopped, windows closed")
    }
}