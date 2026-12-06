import AppKit

/// A click-through black panel over the built-in display that darkens it past
/// the lowest backlight level macOS allows.
final class DimOverlay {
    private var window: NSWindow?
    private var screenObserver: NSObjectProtocol?

    /// 0 shows nothing, 1 is fully black. Callers keep it below 1.
    var amount: Double = 0.5 {
        didSet { window?.alphaValue = amount }
    }

    var isShown: Bool { window != nil }

    func show() {
        guard window == nil else { return }
        rebuild()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuild() }
        }
    }

    func hide() {
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        screenObserver = nil
        window?.orderOut(nil)
        window = nil
    }

    /// Recreates the panel to follow the built-in screen's current frame,
    /// and removes it while that screen is off (lid closed).
    private func rebuild() {
        window?.orderOut(nil)
        window = nil
        guard let screen = BuiltInDisplay.screen else { return }

        let panel = NSPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.setFrame(screen.frame, display: false)
        panel.backgroundColor = .black
        panel.isOpaque = false
        panel.hasShadow = false
        panel.alphaValue = amount
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.sharingType = .none
        panel.orderFrontRegardless()
        window = panel
    }
}
