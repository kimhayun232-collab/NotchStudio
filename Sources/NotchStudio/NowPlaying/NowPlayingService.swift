import AppKit
import Combine

/// Combines every now-playing source and publishes the one worth showing:
/// whatever is playing, otherwise whatever was paused most recently.
///
/// Sources, in order of preference:
/// 1. `MediaRemoteSource`: any app, including browsers. Private API, and limited on macOS 15.4+.
/// 2. `ScriptablePlayerSource` for Music and for Spotify: public AppleScript interfaces.
final class NowPlayingService: ObservableObject {
    @Published private(set) var info: NowPlayingInfo?

    private let sources: [NowPlayingSource]
    private weak var activeSource: NowPlayingSource?

    init() {
        sources = [
            MediaRemoteSource(),
            ScriptablePlayerSource(player: .music),
            ScriptablePlayerSource(player: .spotify),
        ]
    }

    func start() {
        for source in sources {
            source.onChange = { [weak self] in self?.recompute() }
            source.start()
        }
    }

    func refresh() {
        sources.forEach { $0.refresh() }
    }

    func send(_ command: MediaCommand) {
        activeSource?.send(command)
    }

    func seek(to time: TimeInterval) {
        activeSource?.seek(to: time)
    }

    /// Brings the playing app to the front (clicking the artwork does this).
    func openSourceApp() {
        guard let bundleID = info?.bundleIdentifier,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    private func recompute() {
        let candidates = sources.compactMap { source -> (NowPlayingSource, NowPlayingInfo)? in
            source.info.map { (source, $0) }
        }
        let chosen = candidates.first(where: { $0.1.isPlaying })
            ?? candidates.max(by: { $0.0.lastUpdate < $1.0.lastUpdate })

        activeSource = chosen?.0
        if info != chosen?.1 {
            info = chosen?.1
        }
    }
}
