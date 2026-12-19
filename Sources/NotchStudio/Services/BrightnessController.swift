import CoreGraphics
import Foundation

/// Reads and sets the built-in display's brightness.
///
/// macOS has no public API for this, so NotchStudio loads Apple's private
/// DisplayServices framework at runtime (the same approach other notch and
/// brightness utilities use). If the functions aren't found, brightness features
/// simply turn off; nothing crashes.
final class BrightnessController {
    private typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightness = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private let getBrightness: GetBrightness?
    private let setBrightness: SetBrightness?

    init() {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        if let handle = dlopen(path, RTLD_NOW) {
            getBrightness = dlsym(handle, "DisplayServicesGetBrightness").map { unsafeBitCast($0, to: GetBrightness.self) }
            setBrightness = dlsym(handle, "DisplayServicesSetBrightness").map { unsafeBitCast($0, to: SetBrightness.self) }
        } else {
            getBrightness = nil
            setBrightness = nil
        }
    }

    var isAvailable: Bool {
        getBrightness != nil && setBrightness != nil && builtInDisplay != nil
    }

    /// 0...1, or nil if the built-in display can't be read (e.g. the lid is closed).
    func level() -> Float? {
        guard let getBrightness, let display = builtInDisplay else { return nil }
        var value: Float = 0
        return getBrightness(display, &value) == 0 ? value : nil
    }

    func setLevel(_ value: Float) {
        guard let setBrightness, let display = builtInDisplay else { return }
        _ = setBrightness(display, value.clamped(to: 0...1))
    }

    private var builtInDisplay: CGDirectDisplayID? {
        var count: UInt32 = 0
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        guard CGGetOnlineDisplayList(UInt32(displays.count), &displays, &count) == .success else { return nil }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }
}
