import Combine
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage(Preferences.showVolumeHUD) private var showVolumeHUD = true
    @AppStorage(Preferences.showBrightnessHUD) private var showBrightnessHUD = true
    @AppStorage(Preferences.replaceSystemHUD) private var replaceSystemHUD = false
    @AppStorage(Preferences.showNowPlaying) private var showNowPlaying = true
    @AppStorage(Preferences.hoverToPeek) private var hoverToPeek = true

    @State private var accessibilityTrusted = Permissions.isAccessibilityTrusted
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var launchAtLoginError: String?

    private let permissionCheck = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section("Volume & Brightness") {
                Toggle("Show volume in the notch", isOn: $showVolumeHUD)
                Toggle("Show brightness in the notch", isOn: $showBrightnessHUD)
                Toggle("Replace the system indicator", isOn: $replaceSystemHUD)
                    .onChange(of: replaceSystemHUD) { _, enabled in
                        if enabled && !Permissions.isAccessibilityTrusted {
                            Permissions.requestAccessibility()
                        }
                    }

                if replaceSystemHUD && !accessibilityTrusted {
                    HStack(alignment: .firstTextBaseline) {
                        Label("Needs Accessibility access to catch the volume and brightness keys.",
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.secondary)
                            .font(.callout)
                        Spacer()
                        Button("Open Settings") {
                            Permissions.requestAccessibility()
                            Permissions.openAccessibilitySettings()
                        }
                    }
                }
            }

            Section("Now Playing") {
                Toggle("Show what's playing", isOn: $showNowPlaying)
                Toggle("Swell the notch when the pointer is on it", isOn: $hoverToPeek)
                Text("Rest the pointer on the notch and swipe down with two fingers to open the player. Move away or click elsewhere to close it.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        setLaunchAtLogin(enabled)
                    }
                if let launchAtLoginError {
                    Text(launchAtLoginError)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                HStack {
                    Text("NotchStudio \(Self.version)")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Link("Source code", destination: URL(string: "https://github.com/kimhayun232-collab/NotchStudio")!)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(permissionCheck) { _ in
            accessibilityTrusted = Permissions.isAccessibilityTrusted
        }
        .onAppear {
            NSApp.activate()
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLoginError = nil
        } catch {
            launchAtLoginError = "Launch at login works when NotchStudio runs as an app (see scripts/build-app.sh), not from Xcode."
        }
    }

    private static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }
}
