import AppKit
import Foundation

/// Now-playing information for any app, through Apple's private MediaRemote framework.
///
/// MediaRemote is what Control Center uses. It isn't public API, so the functions are
/// looked up at runtime and everything degrades quietly if they're missing.
/// Note: starting with macOS 15.4, Apple only answers these calls for its own apps,
/// so on current systems this source usually stays empty and the AppleScript sources
/// (Music, Spotify) take over.
final class MediaRemoteSource: NowPlayingSource {
    private(set) var info: NowPlayingInfo?
    private(set) var lastUpdate = Date.distantPast
    var onChange: (() -> Void)?

    private typealias RegisterForNotifications = @convention(c) (DispatchQueue) -> Void
    private typealias GetNowPlayingInfo = @convention(c) (DispatchQueue, @escaping @convention(block) (CFDictionary?) -> Void) -> Void
    private typealias SendCommand = @convention(c) (UInt32, CFDictionary?) -> Bool
    private typealias SetElapsedTime = @convention(c) (Double) -> Void

    private var registerForNotifications: RegisterForNotifications?
    private var getNowPlayingInfo: GetNowPlayingInfo?
    private var sendCommand: SendCommand?
    private var setElapsedTime: SetElapsedTime?

    private var observers: [NSObjectProtocol] = []
    private var lastArtworkData: Data?

    init() {
        let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        guard let handle = dlopen(path, RTLD_NOW) else { return }

        func load<T>(_ name: String, as type: T.Type) -> T? {
            dlsym(handle, name).map { unsafeBitCast($0, to: type) }
        }
        registerForNotifications = load("MRMediaRemoteRegisterForNowPlayingNotifications", as: RegisterForNotifications.self)
        getNowPlayingInfo = load("MRMediaRemoteGetNowPlayingInfo", as: GetNowPlayingInfo.self)
        sendCommand = load("MRMediaRemoteSendCommand", as: SendCommand.self)
        setElapsedTime = load("MRMediaRemoteSetElapsedTime", as: SetElapsedTime.self)
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    func start() {
        guard let registerForNotifications, getNowPlayingInfo != nil else { return }
        registerForNotifications(DispatchQueue.main)

        let names = [
            "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
            "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
            "kMRMediaRemoteNowPlayingApplicationDidChangeNotification",
        ]
        for name in names {
            observers.append(NotificationCenter.default.addObserver(
                forName: Notification.Name(name), object: nil, queue: .main
            ) { [weak self] _ in
                self?.refresh()
            })
        }
        refresh()
    }

    func refresh() {
        getNowPlayingInfo?(DispatchQueue.main) { [weak self] dictionary in
            let values = (dictionary.map { $0 as NSDictionary }) as? [String: Any]
            self?.apply(values)
        }
    }

    func send(_ command: MediaCommand) {
        let code: UInt32
        switch command {
        case .togglePlayPause: code = 2 // kMRTogglePlayPause
        case .nextTrack: code = 4 // kMRNextTrack
        case .previousTrack: code = 5 // kMRPreviousTrack
        }
        _ = sendCommand?(code, nil)
    }

    func seek(to time: TimeInterval) {
        setElapsedTime?(time)
    }

    private func apply(_ values: [String: Any]?) {
        guard let values,
              let title = values["kMRMediaRemoteNowPlayingInfoTitle"] as? String,
              !title.isEmpty
        else {
            if info != nil {
                info = nil
                lastUpdate = Date()
                onChange?()
            }
            return
        }

        let artworkData = values["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
        var artwork = info?.artwork
        var accent = info?.accentColor
        if artworkData != lastArtworkData {
            lastArtworkData = artworkData
            artwork = artworkData.flatMap(NSImage.init(data:))
            accent = artwork?.notchAccentColor
        }

        let rate = values["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double
        let next = NowPlayingInfo(
            title: title,
            artist: values["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? "",
            album: values["kMRMediaRemoteNowPlayingInfoAlbum"] as? String ?? "",
            artwork: artwork,
            accentColor: accent,
            duration: values["kMRMediaRemoteNowPlayingInfoDuration"] as? Double,
            elapsed: values["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? Double,
            elapsedUpdatedAt: values["kMRMediaRemoteNowPlayingInfoTimestamp"] as? Date ?? Date(),
            isPlaying: (rate ?? 0) > 0,
            sourceName: "",
            bundleIdentifier: nil
        )

        if next != info {
            info = next
            lastUpdate = Date()
            onChange?()
        }
    }
}
