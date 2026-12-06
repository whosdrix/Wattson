import SwiftUI

@main
struct WattsonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContentView()
                .environment(model)
        } label: {
            MenuBarLabel(isAwake: model.keepAwake.isActive)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppModel.shared.start()
        #if DEBUG
        if CommandLine.arguments.contains("-previewMenu") { showMenuPreviewWindow() }
        let seconds = UserDefaults.standard.integer(forKey: "testSessionSeconds")
        if seconds > 0 {
            AppModel.shared.keepAwake.start(.until(.now.addingTimeInterval(TimeInterval(seconds))))
        }
        #endif
    }

    #if DEBUG
    /// Debug only: shows the menu content in a normal window so it can be screenshotted and clicked in tests.
    private var previewWindow: NSWindow?
    private func showMenuPreviewWindow() {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Menu Preview"
        window.contentView = NSHostingView(rootView: MenuContentView().environment(AppModel.shared))
        window.center()
        window.isReleasedWhenClosed = false
        window.orderFrontRegardless()
        previewWindow = window
    }
    #endif

    func applicationWillTerminate(_ notification: Notification) {
        AppModel.shared.keepAwake.prepareForTermination()
    }
}
