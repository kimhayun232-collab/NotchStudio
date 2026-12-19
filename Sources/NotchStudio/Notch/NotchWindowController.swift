import AppKit
import SwiftUI

/// Owns the notch panel and turns raw mouse and trackpad events into
/// hover, click-outside and swipe events for the view model.
final class NotchWindowController {
    private let viewModel: NotchViewModel
    private let panel: NotchPanel
    private var monitors: [Any] = []

    init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
        panel = NotchPanel(contentRect: Self.panelFrame(for: viewModel.geometry))

        let hostingView = FirstMouseHostingView(rootView: NotchRootView(viewModel: viewModel))
        hostingView.sizingOptions = []
        panel.contentView = hostingView

        viewModel.onInteractivityChange = { [weak self] interactive in
            self?.panel.ignoresMouseEvents = !interactive
        }
    }

    deinit {
        monitors.forEach(NSEvent.removeMonitor)
    }

    func show() {
        panel.orderFrontRegardless()
        installMonitors()
    }

    func updateGeometry(_ geometry: NotchGeometry) {
        guard geometry != viewModel.geometry else { return }
        viewModel.geometry = geometry
        panel.setFrame(Self.panelFrame(for: geometry), display: true)
    }

    static func panelFrame(for geometry: NotchGeometry) -> NSRect {
        let size = NotchMetrics.panelSize
        return NSRect(
            x: geometry.notchFrame.midX - size.width / 2,
            y: geometry.screenFrame.maxY - size.height,
            width: size.width,
            height: size.height
        )
    }

    // MARK: - Event monitors

    private func installMonitors() {
        let pointerEvents: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]

        // Pointer anywhere on screen (other apps) ...
        addGlobalMonitor(pointerEvents) { [weak self] _ in
            self?.pointerMoved()
        }
        // ... and over the notch itself, once the panel accepts mouse events.
        addLocalMonitor(pointerEvents) { [weak self] event in
            self?.pointerMoved()
            return event
        }

        // A click in another app closes the open player.
        addGlobalMonitor([.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.viewModel.clickedOutside()
        }
        // A click on the panel but outside the notch's shape does the same.
        addLocalMonitor([.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            if !self.viewModel.hitRect().contains(NSEvent.mouseLocation) {
                self.viewModel.clickedOutside()
            }
            return event
        }

        // Two-finger swipes over the notch open and close the player.
        addLocalMonitor([.scrollWheel]) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            return self.viewModel.handleScroll(event) ? nil : event
        }
    }

    private func pointerMoved() {
        viewModel.updatePointer(isInside: viewModel.hitRect().contains(NSEvent.mouseLocation))
    }

    private func addGlobalMonitor(_ mask: NSEvent.EventTypeMask, handler: @escaping (NSEvent) -> Void) {
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handler) {
            monitors.append(monitor)
        }
    }

    private func addLocalMonitor(_ mask: NSEvent.EventTypeMask, handler: @escaping (NSEvent) -> NSEvent?) {
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: mask, handler: handler) {
            monitors.append(monitor)
        }
    }
}
