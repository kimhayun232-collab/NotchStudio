import AppKit
import CoreGraphics

enum MediaKey {
    case volumeUp, volumeDown, mute, brightnessUp, brightnessDown

    /// Key codes from IOKit's ev_keymap.h (NX_KEYTYPE_*).
    init?(code: Int) {
        switch code {
        case 0: self = .volumeUp
        case 1: self = .volumeDown
        case 2: self = .brightnessUp
        case 3: self = .brightnessDown
        case 7: self = .mute
        default: return nil
        }
    }
}

/// Catches the volume and brightness keys before macOS shows its own HUD,
/// so NotchStudio can change the level and show the notch indicator instead.
///
/// Uses a CGEvent tap on "system defined" events, which needs Accessibility access.
/// The handler runs on the main thread; returning true swallows the key.
final class MediaKeyTap {
    /// (key, fine step with ⌥⇧) -> handled
    var handler: ((MediaKey, Bool) -> Bool)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var swallowedKeys = Set<Int>()

    var isRunning: Bool { tap != nil }

    /// Returns false if the tap couldn't be created (usually: no Accessibility access yet).
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }

        let systemDefinedMask = CGEventMask(1 << 14) // NX_SYSDEFINED
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let tap = Unmanaged<MediaKeyTap>.fromOpaque(userInfo).takeUnretainedValue()
            return tap.handle(type: type, event: event)
        }

        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: systemDefinedMask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        tap = port
        runLoopSource = source
        return true
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CFMachPortInvalidate(tap)
        self.tap = nil
        runLoopSource = nil
        swallowedKeys.removeAll()
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let passThrough = Unmanaged.passUnretained(event)

        // macOS disables a tap that is too slow; turn it straight back on.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return passThrough
        }

        guard type.rawValue == 14,
              let nsEvent = NSEvent(cgEvent: event),
              nsEvent.type == .systemDefined,
              nsEvent.subtype.rawValue == 8 // NX_SUBTYPE_AUX_CONTROL_BUTTONS
        else { return passThrough }

        let data = nsEvent.data1
        let code = (data & 0xFFFF_0000) >> 16
        let flags = data & 0x0000_FFFF
        let isKeyDown = ((flags & 0xFF00) >> 8) == 0x0A

        guard let key = MediaKey(code: code) else { return passThrough }

        if isKeyDown {
            let fineStep = nsEvent.modifierFlags.contains([.option, .shift])
            if handler?(key, fineStep) == true {
                swallowedKeys.insert(code)
                return nil
            }
            return passThrough
        }

        // Key up: swallow it too if we swallowed the key down.
        return swallowedKeys.remove(code) != nil ? nil : passThrough
    }
}
