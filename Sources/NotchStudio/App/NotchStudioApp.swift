import SwiftUI

/// Entry point. NotchStudio lives in the notch and the menu bar; it has no Dock icon
/// and no main window, only a small menu bar item and a Settings window.
@main
struct NotchStudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("NotchStudio", systemImage: "rectangle.topthird.inset.filled") {
            MenuBarMenu()
        }

        Settings {
            SettingsView()
        }
    }
}

private struct MenuBarMenu: View {
    var body: some View {
        SettingsLink {
            Text("Settings…")
        }
        .keyboardShortcut(",")

        Divider()

        Button("Quit NotchStudio") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
