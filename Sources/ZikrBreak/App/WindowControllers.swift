import AppKit
import SwiftUI

/// Borderless panel that can take focus, so the break card is exactly the
/// designed size (no title-bar inset) while its buttons stay interactive.
final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    var onSpace: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 49, !event.isARepeat,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty {
            onSpace?()
            return
        }
        super.keyDown(with: event)
    }
}

/// Owns the floating break panel. A panel (not a SwiftUI `Window`) is used so
/// the window can be presented programmatically from the scheduler and closed
/// on auto-close without scene bookkeeping.
@MainActor
final class BreakWindowController {

    private var panel: FloatingPanel?
    private var keyMonitor: Any?

    var isVisible: Bool { panel?.isVisible == true }

    func show<Content: View>(rootView: Content, onSpace: (() -> Void)? = nil) {
        close()

        let hosting = NSHostingView(rootView: rootView)
        hosting.wantsLayer = true
        hosting.layer?.cornerRadius = 16
        hosting.layer?.masksToBounds = true
        hosting.frame = NSRect(origin: .zero, size: Theme.breakSize)

        let panel = FloatingPanel(
            contentRect: NSRect(origin: .zero, size: Theme.breakSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.contentView = hosting
        panel.center()
        panel.onSpace = onSpace

        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.panel = panel

        // A local monitor makes Space work no matter which subview has focus;
        // the panel's `keyDown` stays as a fallback.
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = self.panel, panel.isKeyWindow else { return event }
            guard event.keyCode == 49, !event.isARepeat,
                  event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty
            else { return event }
            panel.onSpace?()
            return nil
        }
    }

    func close() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        guard let panel else { return }
        panel.orderOut(nil)
        panel.close()
        self.panel = nil
    }
}

/// Owns the settings window (single instance).
@MainActor
final class SettingsWindowController {

    private var window: NSWindow?

    func show<Content: View>(rootView: Content) {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hosting = NSHostingView(rootView: rootView)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Theme.settingsSize),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Zikr Break — Settings"
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.backgroundColor = NSColor(Theme.emeraldDeep)
        window.contentView = hosting
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.window = window
    }

    func close() {
        guard let window else { return }
        window.orderOut(nil)
        window.close()
        self.window = nil
    }
}
