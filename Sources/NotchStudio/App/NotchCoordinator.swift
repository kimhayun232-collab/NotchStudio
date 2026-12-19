import AppKit
import Combine

/// Wires the services (volume, brightness, media keys, now playing) to the notch.
final class NotchCoordinator {
    private let volume: VolumeController
    private let brightness = BrightnessController()
    private let mediaKeys = MediaKeyTap()
    private let nowPlaying: NowPlayingService
    private let viewModel: NotchViewModel
    private var windowController: NotchWindowController?

    private var observers: [NSObjectProtocol] = []
    private var accessibilityTimer: Timer?
    private var brightnessTimer: Timer?
    private var lastPolledBrightness: Float?

    init() {
        let volume = VolumeController()
        let nowPlaying = NowPlayingService()
        self.volume = volume
        self.nowPlaying = nowPlaying
        viewModel = NotchViewModel(
            geometry: NotchGeometry.current(),
            nowPlaying: nowPlaying,
            volume: volume
        )
    }

    func start() {
        let windowController = NotchWindowController(viewModel: viewModel)
        windowController.show()
        self.windowController = windowController

        volume.onExternalChange = { [weak self] level, muted in
            guard Preferences.bool(Preferences.showVolumeHUD) else { return }
            self?.viewModel.showHUD(.volume(muted: muted), level: Double(level))
        }
        volume.startObserving()

        mediaKeys.handler = { [weak self] key, fineStep in
            self?.handleMediaKey(key, fineStep: fineStep) ?? false
        }

        nowPlaying.start()

        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.windowController?.updateGeometry(NotchGeometry.current())
        })
        observers.append(center.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.applyPreferences()
        })

        applyPreferences()
    }

    func stop() {
        mediaKeys.stop()
        accessibilityTimer?.invalidate()
        brightnessTimer?.invalidate()
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
    }

    // MARK: - Preferences

    private func applyPreferences() {
        viewModel.preferencesChanged()

        if Preferences.bool(Preferences.replaceSystemHUD) {
            if Permissions.isAccessibilityTrusted {
                accessibilityTimer?.invalidate()
                accessibilityTimer = nil
                _ = mediaKeys.start()
            } else {
                mediaKeys.stop()
                waitForAccessibility()
            }
        } else {
            accessibilityTimer?.invalidate()
            accessibilityTimer = nil
            mediaKeys.stop()
        }

        updateBrightnessPolling()
    }

    /// The tap needs Accessibility access. Once the user grants it in System Settings,
    /// start the tap without asking them to relaunch.
    private func waitForAccessibility() {
        guard accessibilityTimer == nil else { return }
        accessibilityTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] timer in
            guard Permissions.isAccessibilityTrusted else { return }
            timer.invalidate()
            self?.accessibilityTimer = nil
            self?.applyPreferences()
        }
    }

    /// Without the media key tap there is no public way to hear about brightness
    /// changes, so NotchStudio samples the built-in display's brightness instead.
    /// Only jumps the size of a key press count, so ambient light adjustments stay quiet.
    private func updateBrightnessPolling() {
        let shouldPoll = Preferences.bool(Preferences.showBrightnessHUD)
            && !mediaKeys.isRunning
            && brightness.isAvailable

        guard shouldPoll else {
            brightnessTimer?.invalidate()
            brightnessTimer = nil
            lastPolledBrightness = nil
            return
        }
        guard brightnessTimer == nil else { return }

        lastPolledBrightness = brightness.level()
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.pollBrightness()
        }
        RunLoop.main.add(timer, forMode: .common)
        brightnessTimer = timer
    }

    private func pollBrightness() {
        guard let level = brightness.level() else { return }
        defer { lastPolledBrightness = level }
        guard let last = lastPolledBrightness, abs(level - last) > 0.03 else { return }
        viewModel.showHUD(.brightness, level: Double(level))
    }

    // MARK: - Media keys

    /// Returns true when NotchStudio handled the key, which also hides the system HUD.
    private func handleMediaKey(_ key: MediaKey, fineStep: Bool) -> Bool {
        let step: Float = fineStep ? 1.0 / 64.0 : 1.0 / 16.0

        switch key {
        case .volumeUp, .volumeDown:
            guard volume.isAvailable else { return false }
            let current = volume.isMuted ? 0 : volume.level
            let next = Self.stepped(current, by: step, up: key == .volumeUp)
            volume.setMuted(next == 0)
            volume.setLevel(next)
            if Preferences.bool(Preferences.showVolumeHUD) {
                viewModel.showHUD(.volume(muted: next == 0), level: Double(next))
            }
            return true

        case .mute:
            guard volume.isAvailable else { return false }
            let muted = !volume.isMuted
            volume.setMuted(muted)
            if Preferences.bool(Preferences.showVolumeHUD) {
                viewModel.showHUD(.volume(muted: muted), level: muted ? 0 : Double(volume.level))
            }
            return true

        case .brightnessUp, .brightnessDown:
            guard let current = brightness.level() else { return false }
            let next = Self.stepped(current, by: step, up: key == .brightnessUp)
            brightness.setLevel(next)
            if Preferences.bool(Preferences.showBrightnessHUD) {
                viewModel.showHUD(.brightness, level: Double(next))
            }
            return true
        }
    }

    /// Moves to the next step on a fixed grid, the way macOS does (16 steps, or 64 with ⌥⇧).
    static func stepped(_ value: Float, by step: Float, up: Bool) -> Float {
        let index = (value / step).rounded()
        let next = (index + (up ? 1 : -1)) * step
        return min(max(next, 0), 1)
    }
}
