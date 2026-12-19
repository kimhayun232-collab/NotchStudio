import AppKit

/// Where the notch is, in screen coordinates (origin at the bottom-left, like AppKit).
struct NotchGeometry: Equatable {
    /// The full frame of the screen that holds the notch.
    var screenFrame: CGRect
    /// The hardware notch (or a virtual one on screens without a notch).
    var notchFrame: CGRect
    var hasHardwareNotch: Bool

    var notchSize: CGSize { notchFrame.size }

    static func current() -> NotchGeometry {
        let screens = NSScreen.screens
        guard let screen = screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main ?? screens.first else {
            // No screen at all (e.g. a headless session). Keep a sensible default.
            let frame = CGRect(x: 0, y: 0, width: 1512, height: 982)
            return NotchGeometry(screenFrame: frame, notchFrame: virtualNotch(in: frame, height: 32), hasHardwareNotch: false)
        }

        let frame = screen.frame
        let topInset = screen.safeAreaInsets.top

        if topInset > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            // The notch is the gap between the two usable areas beside it.
            let notchMinX = frame.minX + left.width
            let notchMaxX = frame.maxX - right.width
            let notch = CGRect(
                x: notchMinX,
                y: frame.maxY - topInset,
                width: max(notchMaxX - notchMinX, 120),
                height: topInset
            )
            return NotchGeometry(screenFrame: frame, notchFrame: notch, hasHardwareNotch: true)
        }

        // External display or a Mac without a notch: draw a virtual one under the menu bar.
        let menuBarHeight = max(frame.maxY - screen.visibleFrame.maxY, 24)
        return NotchGeometry(
            screenFrame: frame,
            notchFrame: virtualNotch(in: frame, height: menuBarHeight),
            hasHardwareNotch: false
        )
    }

    private static func virtualNotch(in frame: CGRect, height: CGFloat) -> CGRect {
        let width: CGFloat = 190
        return CGRect(x: frame.midX - width / 2, y: frame.maxY - height, width: width, height: height)
    }
}
