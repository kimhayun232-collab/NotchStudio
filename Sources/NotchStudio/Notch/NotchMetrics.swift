import CoreGraphics

/// Sizes used by the notch. All widths include the two small "ears" at the top corners.
enum NotchMetrics {
    /// The transparent panel the notch is drawn in. Larger than the open player so its shadow fits.
    static let panelSize = CGSize(width: 720, height: 320)

    /// Width added on each side of the notch while the volume / brightness indicator shows.
    static let hudWing: CGFloat = 104
    /// Width added on each side while music is playing.
    static let musicWing: CGFloat = 46
    /// How much the notch swells while the pointer rests on it.
    static let hoverGrowth = CGSize(width: 16, height: 5)

    /// The open player.
    static let expandedMinWidth: CGFloat = 540
    static let expandedExtraHeight: CGFloat = 158

    /// Finger travel (points) that opens the player completely.
    static let dragDistance: CGFloat = 140

    /// Corner radii: the concave ears at the top and the rounded corners at the bottom.
    static let closedEarRadius: CGFloat = 6
    static let openEarRadius: CGFloat = 14
    static let closedBottomRadius: CGFloat = 10
    static let openBottomRadius: CGFloat = 28
}
