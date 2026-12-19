import AppKit
import QuartzCore
import SwiftUI

/// Drives one value with SwiftUI's `Spring` model, frame by frame.
///
/// SwiftUI's implicit animations can't follow a finger and then let go with the
/// finger's speed. This driver can: while a gesture is active, `track(to:velocity:)`
/// moves the value directly; when the gesture ends, `animate(to:spring:initialVelocity:)`
/// starts a spring from the current position *and* the current velocity, so the
/// motion never jumps or stalls at the hand-off. Retargeting a running animation
/// keeps its velocity too.
final class SpringDriver: NSObject {
    private struct Segment {
        let from: Double
        let delta: Double
        let initialVelocity: Double
        let spring: Spring
        let startTime: CFTimeInterval
        let duration: TimeInterval
    }

    private(set) var value: Double
    private(set) var velocity: Double = 0
    private(set) var target: Double
    var onChange: ((Double) -> Void)?

    private var segment: Segment?
    private var displayLink: CADisplayLink?
    private var fallbackTimer: Timer?

    init(value: Double) {
        self.value = value
        self.target = value
        super.init()
    }

    var isAnimating: Bool { segment != nil }

    /// Moves the value directly, for example while fingers are on the trackpad.
    func track(to newValue: Double, velocity newVelocity: Double) {
        segment = nil
        stopTicking()
        value = newValue
        velocity = newVelocity
        target = newValue
        onChange?(value)
    }

    /// Springs to `newTarget`. Without an explicit velocity, the current one is kept.
    func animate(to newTarget: Double, spring: Spring, initialVelocity: Double? = nil) {
        let startVelocity = initialVelocity ?? velocity
        let delta = newTarget - value
        target = newTarget

        if abs(delta) < 0.0001 && abs(startVelocity) < 0.001 {
            segment = nil
            stopTicking()
            value = newTarget
            velocity = 0
            onChange?(value)
            return
        }

        let duration = spring.settlingDuration(target: delta, initialVelocity: startVelocity, epsilon: 0.0005)
        segment = Segment(
            from: value,
            delta: delta,
            initialVelocity: startVelocity,
            spring: spring,
            startTime: CACurrentMediaTime(),
            duration: max(duration, 0.016)
        )
        startTicking()
    }

    /// Freezes the value where it is (used when a new gesture grabs a moving notch).
    func stop() {
        segment = nil
        stopTicking()
    }

    @objc private func tick() {
        guard let segment else {
            stopTicking()
            return
        }
        let elapsed = CACurrentMediaTime() - segment.startTime
        if elapsed >= segment.duration {
            value = segment.from + segment.delta
            velocity = 0
            self.segment = nil
            stopTicking()
        } else {
            value = segment.from + segment.spring.value(
                target: segment.delta,
                initialVelocity: segment.initialVelocity,
                time: elapsed
            )
            velocity = segment.spring.velocity(
                target: segment.delta,
                initialVelocity: segment.initialVelocity,
                time: elapsed
            )
        }
        onChange?(value)
    }

    private func startTicking() {
        guard displayLink == nil, fallbackTimer == nil else { return }
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let link = screen.displayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            displayLink = link
        } else {
            let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
                self?.tick()
            }
            RunLoop.main.add(timer, forMode: .common)
            fallbackTimer = timer
        }
    }

    private func stopTicking() {
        displayLink?.invalidate()
        displayLink = nil
        fallbackTimer?.invalidate()
        fallbackTimer = nil
    }
}
