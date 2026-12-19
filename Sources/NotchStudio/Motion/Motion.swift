import SwiftUI

/// Every motion in NotchStudio is a spring described by duration and bounce,
/// never by mass, stiffness and damping, and never by an ease-in-out curve.
///
/// - `duration` is the perceptual duration: how long the spring takes to look settled.
/// - `bounce` is 0 for ordinary UI changes, and 0.1 – 0.3 for things that react
///   directly to the user's hand (hover, press, swipe), so they feel alive.
enum Motion {
    // Ordinary UI: no bounce.
    static let standard = Spring(duration: 0.32, bounce: 0)
    static let content = Spring(duration: 0.28, bounce: 0)
    static let hudDismiss = Spring(duration: 0.36, bounce: 0)
    static let collapse = Spring(duration: 0.3, bounce: 0)
    static let hoverRelease = Spring(duration: 0.3, bounce: 0)

    // Responds to the user's hand: a little bounce.
    static let hudAppear = Spring(duration: 0.3, bounce: 0.15)
    static let hoverSwell = Spring(duration: 0.34, bounce: 0.25)
    static let expand = Spring(duration: 0.5, bounce: 0.2)
    static let press = Spring(duration: 0.22, bounce: 0.3)

    /// How long the volume / brightness indicator stays after the last change.
    static let hudLifetime: TimeInterval = 1.0
}
