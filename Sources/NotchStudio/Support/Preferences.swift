import Foundation

/// UserDefaults keys. The Settings window reads and writes them with @AppStorage.
enum Preferences {
    static let showVolumeHUD = "showVolumeHUD"
    static let showBrightnessHUD = "showBrightnessHUD"
    static let replaceSystemHUD = "replaceSystemHUD"
    static let showNowPlaying = "showNowPlaying"
    static let hoverToPeek = "hoverToPeek"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            showVolumeHUD: true,
            showBrightnessHUD: true,
            replaceSystemHUD: false,
            showNowPlaying: true,
            hoverToPeek: true,
        ])
    }

    static func bool(_ key: String) -> Bool {
        UserDefaults.standard.bool(forKey: key)
    }
}
