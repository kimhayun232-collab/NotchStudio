import AppKit
import SwiftUI

enum MediaCommand {
    case togglePlayPause
    case nextTrack
    case previousTrack
}

/// A snapshot of what's playing.
struct NowPlayingInfo: Equatable {
    var title: String
    var artist: String
    var album: String
    var artwork: NSImage?
    var accentColor: NSColor?
    var duration: TimeInterval?
    /// Playback position at `elapsedUpdatedAt`.
    var elapsed: TimeInterval?
    var elapsedUpdatedAt: Date
    var isPlaying: Bool
    /// The app that's playing, e.g. "Music".
    var sourceName: String
    var bundleIdentifier: String?

    /// Position now, extrapolated from the last report while playing.
    func elapsed(at date: Date) -> TimeInterval? {
        guard let elapsed else { return nil }
        var value = elapsed
        if isPlaying { value += date.timeIntervalSince(elapsedUpdatedAt) }
        if let duration, duration > 0 { value = min(value, duration) }
        return max(value, 0)
    }

    var accent: Color {
        accentColor.map(Color.init(nsColor:)) ?? .white
    }

    /// Same track, regardless of position or play state.
    func isSameTrack(as other: NowPlayingInfo?) -> Bool {
        guard let other else { return false }
        return title == other.title && artist == other.artist && album == other.album
    }
}

/// Something that can report and control playback.
protocol NowPlayingSource: AnyObject {
    var info: NowPlayingInfo? { get }
    /// When `info` last changed; used to pick between paused sources.
    var lastUpdate: Date { get }
    var onChange: (() -> Void)? { get set }

    func start()
    func refresh()
    func send(_ command: MediaCommand)
    func seek(to time: TimeInterval)
}
