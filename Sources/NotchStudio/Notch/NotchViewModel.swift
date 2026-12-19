import AppKit
import Combine
import SwiftUI

/// What the volume / brightness indicator is showing.
enum HUDKind: Equatable {
    case volume(muted: Bool)
    case brightness
}

struct HUDState: Equatable {
    var kind: HUDKind
    var level: Double

    var symbolName: String {
        switch kind {
        case .volume(let muted):
            if muted || level <= 0.001 { return "speaker.slash.fill" }
            if level < 0.34 { return "speaker.wave.1.fill" }
            if level < 0.67 { return "speaker.wave.2.fill" }
            return "speaker.wave.3.fill"
        case .brightness:
            return level < 0.5 ? "sun.min.fill" : "sun.max.fill"
        }
    }

    var percent: Int {
        if case .volume(let muted) = kind, muted { return 0 }
        return Int((level * 100).rounded())
    }
}

/// The closed notch shows one of these. The open player is layered on top by `expansion`.
enum CompactContent: Equatable {
    case idle
    case hud
    case music
}

/// All notch state lives here: which content is showing, hover, and how far the player is open.
final class NotchViewModel: ObservableObject {
    @Published var geometry: NotchGeometry
    @Published private(set) var hud: HUDState?
    @Published private(set) var isHovering = false
    /// 0 = closed, 1 = open. Driven by `SpringDriver`, so it can overshoot a little.
    @Published private(set) var expansion: Double = 0
    @Published private(set) var nowPlayingInfo: NowPlayingInfo?

    let nowPlaying: NowPlayingService
    let volume: VolumeController

    /// Tells the window whether it should receive mouse events right now.
    var onInteractivityChange: ((Bool) -> Void)?

    private(set) var isExpandedTarget = false
    private let expansionDriver = SpringDriver(value: 0)
    private var scrollTracker = ScrollTracker()
    private var hudDismissWork: DispatchWorkItem?
    private var isInteractive = false
    private var cancellables = Set<AnyCancellable>()

    init(geometry: NotchGeometry, nowPlaying: NowPlayingService, volume: VolumeController) {
        self.geometry = geometry
        self.nowPlaying = nowPlaying
        self.volume = volume

        expansionDriver.onChange = { [weak self] value in
            self?.expansion = value
            self?.refreshInteractivity()
        }

        nowPlaying.$info
            .removeDuplicates()
            .sink { [weak self] info in
                guard let self else { return }
                let startsOrStops = (info?.isPlaying ?? false) != (self.nowPlayingInfo?.isPlaying ?? false)
                withAnimation(.spring(startsOrStops ? Motion.hudAppear : Motion.content)) {
                    self.nowPlayingInfo = info
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Derived layout

    var compactContent: CompactContent {
        if hud != nil { return .hud }
        if Preferences.bool(Preferences.showNowPlaying), nowPlayingInfo?.isPlaying == true { return .music }
        return .idle
    }

    /// Size of the closed notch for the current content, including hover swell.
    var compactSize: CGSize {
        let notch = geometry.notchSize
        var width = notch.width + 2 * NotchMetrics.closedEarRadius
        var height = notch.height

        switch compactContent {
        case .idle: break
        case .hud: width += 2 * NotchMetrics.hudWing
        case .music: width += 2 * NotchMetrics.musicWing
        }

        if isHovering && Preferences.bool(Preferences.hoverToPeek) {
            width += NotchMetrics.hoverGrowth.width
            height += NotchMetrics.hoverGrowth.height
        }
        return CGSize(width: width, height: height)
    }

    var expandedSize: CGSize {
        let notch = geometry.notchSize
        let width = max(NotchMetrics.expandedMinWidth, notch.width + 2 * 150)
        return CGSize(width: width, height: notch.height + NotchMetrics.expandedExtraHeight)
    }

    /// The size the notch is drawn at this frame.
    var shapeSize: CGSize {
        // Never shrink below the closed size, even if a spring undershoots.
        let progress = CGFloat(max(expansion, 0))
        return .lerp(compactSize, expandedSize, progress)
    }

    var earRadius: CGFloat {
        .lerp(NotchMetrics.closedEarRadius, NotchMetrics.openEarRadius, CGFloat(expansion.clamped(to: 0...1)))
    }

    var bottomRadius: CGFloat {
        let closed = NotchMetrics.closedBottomRadius + (isHovering ? 2 : 0)
        return .lerp(closed, NotchMetrics.openBottomRadius, CGFloat(expansion.clamped(to: 0...1)))
    }

    /// On screens without a hardware notch, an idle notch would be a black blob in
    /// the menu bar, so it fades away until there is something to show.
    var shapeOpacity: Double {
        if geometry.hasHardwareNotch { return 1 }
        if compactContent != .idle || isHovering || expansion > 0.01 { return 1 }
        return 0
    }

    /// The pointer area that counts as "on the notch", in screen coordinates.
    func hitRect() -> CGRect {
        let size = isExpandedTarget ? expandedSize : compactSize
        let margin: CGFloat = isExpandedTarget ? 14 : 4
        let top = geometry.screenFrame.maxY
        return CGRect(
            x: geometry.notchFrame.midX - size.width / 2 - margin,
            y: top - size.height - margin,
            width: size.width + margin * 2,
            height: size.height + margin + 1
        )
    }

    // MARK: - Indicator

    /// Shows the volume or brightness indicator at once and hides it one second after the last change.
    func showHUD(_ kind: HUDKind, level: Double) {
        guard !isExpandedTarget else { return }
        let state = HUDState(kind: kind, level: level.clamped(to: 0...1))

        if hud == nil {
            withAnimation(.spring(Motion.hudAppear)) { hud = state }
        } else if hud != state {
            withAnimation(.spring(Motion.content)) { hud = state }
        }

        hudDismissWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.spring(Motion.hudDismiss)) { self?.hud = nil }
        }
        hudDismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.hudLifetime, execute: work)
    }

    // MARK: - Pointer

    func updatePointer(isInside: Bool) {
        guard isInside != isHovering else { return }

        withAnimation(.spring(isInside ? Motion.hoverSwell : Motion.hoverRelease)) {
            isHovering = isInside
        }

        if !isInside {
            scrollTracker.reset()
            if isExpandedTarget || expansion > 0.001 {
                collapse()
            }
        }
        refreshInteractivity()
    }

    func clickedOutside() {
        if isExpandedTarget || expansion > 0.001 {
            collapse()
        }
    }

    /// A click on the closed notch opens the player.
    func tappedNotch() {
        guard !isExpandedTarget else { return }
        expand()
    }

    // MARK: - Expand / collapse

    func expand(initialVelocity: Double? = nil) {
        isExpandedTarget = true
        hudDismissWork?.cancel()
        if hud != nil {
            withAnimation(.spring(Motion.content)) { hud = nil }
        }
        nowPlaying.refresh()
        expansionDriver.animate(to: 1, spring: Motion.expand, initialVelocity: initialVelocity)
        refreshInteractivity()
    }

    func collapse(initialVelocity: Double? = nil) {
        isExpandedTarget = false
        expansionDriver.animate(to: 0, spring: Motion.collapse, initialVelocity: initialVelocity)
        refreshInteractivity()
    }

    // MARK: - Two-finger swipe

    /// Returns true when the event was used. The player follows the fingers while they
    /// move, and on release springs open or closed carrying the fingers' velocity.
    func handleScroll(_ event: NSEvent) -> Bool {
        // Ordinary mouse wheels: one notch down opens, one notch up closes.
        guard event.hasPreciseScrollingDeltas else {
            let down = fingerDownDelta(event)
            if down > 0.5 { expand() } else if down < -0.5 { collapse() }
            return true
        }

        // Ignore the momentum that follows a swipe; the spring takes over from there.
        guard event.momentumPhase.isEmpty else { return true }

        switch event.phase {
        case .mayBegin, .began:
            expansionDriver.stop()
            scrollTracker.begin(at: expansion, time: event.timestamp)

        case .changed:
            if !scrollTracker.isActive {
                expansionDriver.stop()
                scrollTracker.begin(at: expansion, time: event.timestamp)
            }
            let delta = Double(fingerDownDelta(event) / NotchMetrics.dragDistance)
            scrollTracker.move(by: delta, time: event.timestamp)
            let value = Self.rubberBand(scrollTracker.rawValue)
            expansionDriver.track(to: value, velocity: scrollTracker.velocity)
            if value > 0.02 && hud != nil {
                withAnimation(.spring(Motion.content)) { hud = nil }
            }

        case .ended, .cancelled:
            guard scrollTracker.isActive else { return true }
            let velocity = scrollTracker.velocity
            scrollTracker.reset()
            // Where the notch would come to rest if it kept its speed for a moment.
            let projected = expansion + velocity * 0.18
            if projected > 0.5 {
                expand(initialVelocity: velocity)
            } else {
                collapse(initialVelocity: velocity)
            }

        default:
            break
        }
        return true
    }

    /// Positive when the fingers move down, whatever the natural scrolling setting is.
    private func fingerDownDelta(_ event: NSEvent) -> CGFloat {
        event.isDirectionInvertedFromDevice ? event.scrollingDeltaY : -event.scrollingDeltaY
    }

    /// Past the ends, the notch follows the fingers with resistance instead of stopping dead.
    static func rubberBand(_ value: Double) -> Double {
        if value > 1 { return 1 + (1 - 1 / ((value - 1) * 3 + 1)) * 0.12 }
        if value < 0 { return -(1 - 1 / (-value * 3 + 1)) * 0.06 }
        return value
    }

    // MARK: - Misc

    func preferencesChanged() {
        objectWillChange.send()
    }

    private func refreshInteractivity() {
        let interactive = isHovering || isExpandedTarget || expansion > 0.01
        guard interactive != isInteractive else { return }
        isInteractive = interactive
        onInteractivityChange?(interactive)
    }
}

/// Accumulates trackpad deltas and estimates the fingers' velocity from the last few events.
struct ScrollTracker {
    private(set) var isActive = false
    private(set) var rawValue: Double = 0
    private var samples: [(time: TimeInterval, value: Double)] = []

    mutating func begin(at value: Double, time: TimeInterval) {
        isActive = true
        rawValue = value
        samples = [(time, value)]
    }

    mutating func move(by delta: Double, time: TimeInterval) {
        rawValue += delta
        samples.append((time, rawValue))
        // Keep roughly the last 80 ms: enough to smooth noise, short enough to feel current.
        samples.removeAll { time - $0.time > 0.08 }
        if samples.isEmpty { samples.append((time, rawValue)) }
    }

    /// Progress per second.
    var velocity: Double {
        guard let first = samples.first, let last = samples.last, last.time - first.time > 0.001 else { return 0 }
        return (last.value - first.value) / (last.time - first.time)
    }

    mutating func reset() {
        isActive = false
        samples.removeAll()
    }
}
