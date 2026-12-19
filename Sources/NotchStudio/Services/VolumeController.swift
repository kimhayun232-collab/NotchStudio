import AudioToolbox
import Combine
import CoreAudio
import Foundation

/// Reads, sets and watches the system output volume through Core Audio (public API).
/// Changes from anywhere (keys, Control Center, other apps) are reported through
/// `onExternalChange`, which is what drives the volume indicator.
final class VolumeController: ObservableObject {
    @Published private(set) var level: Float = 0
    @Published private(set) var isMuted = false
    @Published private(set) var isAvailable = false

    /// Called on the main queue whenever the volume or mute state changes.
    var onExternalChange: ((Float, Bool) -> Void)?

    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var deviceListener: AudioObjectPropertyListenerBlock?
    private var defaultDeviceListener: AudioObjectPropertyListenerBlock?
    private var isObserving = false

    deinit {
        removeDeviceListeners()
        if let defaultDeviceListener {
            var address = Self.defaultOutputAddress
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, defaultDeviceListener)
        }
    }

    func startObserving() {
        guard !isObserving else { return }
        isObserving = true

        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.defaultDeviceChanged()
        }
        defaultDeviceListener = listener
        var address = Self.defaultOutputAddress
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, listener)

        attach(to: Self.currentDefaultOutputDevice())
        readState(notify: false)
    }

    // MARK: - Reading and writing

    func setLevel(_ newLevel: Float) {
        var value = Float32(newLevel.clamped(to: 0...1))
        var address = Self.address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        guard AudioObjectHasProperty(deviceID, &address) else { return }
        AudioObjectSetPropertyData(deviceID, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
        level = value
    }

    func setMuted(_ muted: Bool) {
        var value: UInt32 = muted ? 1 : 0
        var address = Self.address(kAudioDevicePropertyMute)
        guard AudioObjectHasProperty(deviceID, &address) else { return }
        AudioObjectSetPropertyData(deviceID, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
        isMuted = muted
    }

    private func readState(notify: Bool) {
        let newLevel = readVolume()
        let newMuted = readMute() ?? false
        let available = newLevel != nil

        let changed = abs((newLevel ?? 0) - level) > 0.0005 || newMuted != isMuted
        if available != isAvailable { isAvailable = available }
        if let newLevel, abs(newLevel - level) > 0.0005 { level = newLevel }
        if newMuted != isMuted { isMuted = newMuted }

        if notify && changed && available {
            onExternalChange?(level, isMuted)
        }
    }

    private func readVolume() -> Float? {
        var address = Self.address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        guard deviceID != Self.unknownDevice, AudioObjectHasProperty(deviceID, &address) else { return nil }
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    private func readMute() -> Bool? {
        var address = Self.address(kAudioDevicePropertyMute)
        guard deviceID != Self.unknownDevice, AudioObjectHasProperty(deviceID, &address) else { return nil }
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &value)
        return status == noErr ? value != 0 : nil
    }

    // MARK: - Device tracking

    private func defaultDeviceChanged() {
        attach(to: Self.currentDefaultOutputDevice())
        // Switching to headphones changes the volume, but that isn't a user adjustment.
        readState(notify: false)
    }

    private func attach(to newDevice: AudioObjectID) {
        guard newDevice != deviceID else { return }
        removeDeviceListeners()
        deviceID = newDevice
        guard newDevice != Self.unknownDevice else { return }

        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.readState(notify: true)
        }
        deviceListener = listener
        for selector in [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute] {
            var address = Self.address(selector)
            if AudioObjectHasProperty(newDevice, &address) {
                AudioObjectAddPropertyListenerBlock(newDevice, &address, .main, listener)
            }
        }
    }

    private func removeDeviceListeners() {
        guard let deviceListener, deviceID != Self.unknownDevice else { return }
        for selector in [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyMute] {
            var address = Self.address(selector)
            AudioObjectRemovePropertyListenerBlock(deviceID, &address, .main, deviceListener)
        }
        self.deviceListener = nil
    }

    // MARK: - Core Audio helpers

    private static let unknownDevice = AudioObjectID(kAudioObjectUnknown)

    private static var defaultOutputAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static func currentDefaultOutputDevice() -> AudioObjectID {
        var deviceID = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = defaultOutputAddress
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        return status == noErr ? deviceID : AudioObjectID(kAudioObjectUnknown)
    }
}
