import AppKit
import Foundation

/// Now playing for Apple Music or Spotify through their public AppleScript interfaces.
///
/// Track changes arrive as distributed notifications, which need no permission.
/// Artwork, the exact position and the transport commands go through AppleScript,
/// which asks once for Automation permission ("NotchStudio wants to control Music").
///
/// Scripts only ever run while the player is already open, so NotchStudio never
/// launches Music or Spotify by itself.
final class ScriptablePlayerSource: NowPlayingSource {
    enum Player {
        case music
        case spotify

        var bundleIdentifier: String {
            switch self {
            case .music: return "com.apple.Music"
            case .spotify: return "com.spotify.client"
            }
        }

        var displayName: String {
            switch self {
            case .music: return "Music"
            case .spotify: return "Spotify"
            }
        }

        var notificationName: Notification.Name {
            switch self {
            case .music: return Notification.Name("com.apple.Music.playerInfo")
            case .spotify: return Notification.Name("com.spotify.client.PlaybackStateChanged")
            }
        }

        /// Spotify reports durations in milliseconds, Music in seconds.
        var durationScale: Double {
            self == .spotify ? 1.0 / 1000.0 : 1.0
        }
    }

    private(set) var info: NowPlayingInfo?
    private(set) var lastUpdate = Date.distantPast
    var onChange: (() -> Void)?

    private let player: Player
    private var playerObservers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []
    private var artworkTask: URLSessionDataTask?
    private var artworkTrackKey: String?

    init(player: Player) {
        self.player = player
    }

    deinit {
        playerObservers.forEach { DistributedNotificationCenter.default().removeObserver($0) }
        workspaceObservers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
    }

    func start() {
        playerObservers.append(DistributedNotificationCenter.default().addObserver(
            forName: player.notificationName, object: nil, queue: .main
        ) { [weak self] notification in
            self?.handlePlayerNotification(notification.userInfo)
        })

        let workspace = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(workspace.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let self,
                  let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == self.player.bundleIdentifier else { return }
            self.update(nil)
        })

        refresh()
    }

    // MARK: - Reading

    /// Asks the player for its full state. Only runs while the player is open.
    func refresh() {
        guard isPlayerRunning else {
            update(nil)
            return
        }

        let script = """
        tell application id "\(player.bundleIdentifier)"
            if player state is stopped then return {"stopped"}
            set t to current track
            return {player state as string, name of t, artist of t, album of t, duration of t, player position}
        end tell
        """
        guard let result = AppleScriptRunner.run(script) else { return }
        guard result.numberOfItems >= 6 else {
            if result.atIndex(1)?.stringValue == "stopped" { update(nil) }
            return
        }

        let state = result.atIndex(1)?.stringValue ?? ""
        let title = result.atIndex(2)?.stringValue ?? ""
        guard !title.isEmpty else {
            update(nil)
            return
        }

        var next = NowPlayingInfo(
            title: title,
            artist: result.atIndex(3)?.stringValue ?? "",
            album: result.atIndex(4)?.stringValue ?? "",
            artwork: nil,
            accentColor: nil,
            duration: result.atIndex(5).map { $0.doubleValue * player.durationScale },
            elapsed: result.atIndex(6)?.doubleValue,
            elapsedUpdatedAt: Date(),
            isPlaying: state == "playing",
            sourceName: player.displayName,
            bundleIdentifier: player.bundleIdentifier
        )
        keepArtwork(into: &next)
        update(next)
        loadArtworkIfNeeded(for: next)
    }

    /// Track changes from the player's own notification. No AppleScript needed for this part.
    private func handlePlayerNotification(_ userInfo: [AnyHashable: Any]?) {
        guard let userInfo else { return }
        let state = (userInfo["Player State"] as? String ?? "").lowercased()
        guard state != "stopped", let title = userInfo["Name"] as? String, !title.isEmpty else {
            update(nil)
            return
        }

        let duration: TimeInterval?
        switch player {
        case .music: duration = (userInfo["Total Time"] as? Double).map { $0 / 1000 }
        case .spotify: duration = (userInfo["Duration"] as? Double).map { $0 / 1000 }
        }

        var next = NowPlayingInfo(
            title: title,
            artist: userInfo["Artist"] as? String ?? "",
            album: userInfo["Album"] as? String ?? "",
            artwork: nil,
            accentColor: nil,
            duration: duration,
            elapsed: nil,
            elapsedUpdatedAt: Date(),
            isPlaying: state == "playing",
            sourceName: player.displayName,
            bundleIdentifier: player.bundleIdentifier
        )
        if let position = userInfo["Playback Position"] as? Double {
            next.elapsed = position
        } else if next.isSameTrack(as: info) {
            next.elapsed = info?.elapsed(at: Date())
        } else {
            next.elapsed = 0
        }
        keepArtwork(into: &next)
        update(next)

        // Fetch the exact position and the artwork in the background of the run loop.
        DispatchQueue.main.async { [weak self] in
            self?.refresh()
        }
    }

    // MARK: - Commands

    func send(_ command: MediaCommand) {
        guard isPlayerRunning else { return }
        let verb: String
        switch command {
        case .togglePlayPause: verb = "playpause"
        case .nextTrack: verb = "next track"
        case .previousTrack: verb = "previous track"
        }
        AppleScriptRunner.run("tell application id \"\(player.bundleIdentifier)\" to \(verb)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.refresh()
        }
    }

    func seek(to time: TimeInterval) {
        guard isPlayerRunning else { return }
        let seconds = String(format: "%.2f", max(time, 0))
        AppleScriptRunner.run("tell application id \"\(player.bundleIdentifier)\" to set player position to \(seconds)")
        if var current = info {
            current.elapsed = time
            current.elapsedUpdatedAt = Date()
            update(current)
        }
    }

    // MARK: - Artwork

    private func keepArtwork(into next: inout NowPlayingInfo) {
        guard next.isSameTrack(as: info) else { return }
        next.artwork = info?.artwork
        next.accentColor = info?.accentColor
    }

    private func loadArtworkIfNeeded(for track: NowPlayingInfo) {
        let key = "\(track.title)\u{1F}\(track.artist)\u{1F}\(track.album)"
        guard track.artwork == nil, artworkTrackKey != key else { return }
        artworkTrackKey = key

        switch player {
        case .music:
            // Music hands over the image bytes directly.
            let script = """
            tell application id "com.apple.Music"
                try
                    return raw data of artwork 1 of current track
                end try
                return ""
            end tell
            """
            if let data = AppleScriptRunner.run(script)?.data, let image = NSImage(data: data) {
                setArtwork(image, forKey: key)
            }

        case .spotify:
            // Spotify hands over a URL to the cover image.
            let script = "tell application id \"com.spotify.client\" to return artwork url of current track"
            guard let urlString = AppleScriptRunner.run(script)?.stringValue,
                  let url = URL(string: urlString), url.scheme == "https" else { return }
            artworkTask?.cancel()
            artworkTask = URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
                guard let data, let image = NSImage(data: data) else { return }
                DispatchQueue.main.async {
                    self?.setArtwork(image, forKey: key)
                }
            }
            artworkTask?.resume()
        }
    }

    private func setArtwork(_ image: NSImage, forKey key: String) {
        guard var current = info, "\(current.title)\u{1F}\(current.artist)\u{1F}\(current.album)" == key else { return }
        current.artwork = image
        current.accentColor = image.notchAccentColor
        update(current)
    }

    // MARK: - Helpers

    private var isPlayerRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: player.bundleIdentifier).isEmpty
    }

    private func update(_ next: NowPlayingInfo?) {
        guard next != info else { return }
        if next == nil { artworkTrackKey = nil }
        info = next
        lastUpdate = Date()
        onChange?()
    }
}

/// Runs AppleScript on the main thread and caches compiled scripts.
enum AppleScriptRunner {
    private static var cache: [String: NSAppleScript] = [:]

    @discardableResult
    static func run(_ source: String) -> NSAppleEventDescriptor? {
        let script: NSAppleScript
        if let cached = cache[source] {
            script = cached
        } else {
            guard let compiled = NSAppleScript(source: source) else { return nil }
            cache[source] = compiled
            script = compiled
        }

        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return result
    }
}
