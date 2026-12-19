import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: NotchCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keeps the app out of the Dock even when it runs as a bare executable from Xcode
        // (the bundled app gets the same behaviour from LSUIElement in Info.plist).
        NSApp.setActivationPolicy(.accessory)
        Preferences.registerDefaults()

        let coordinator = NotchCoordinator()
        coordinator.start()
        self.coordinator = coordinator
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.stop()
    }
}
