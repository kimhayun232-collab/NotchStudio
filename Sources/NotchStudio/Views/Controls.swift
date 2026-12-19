import SwiftUI

/// Buttons in the notch shrink slightly under the finger and spring back with a little bounce.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.84 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.spring(Motion.press), value: configuration.isPressed)
    }
}

/// A thin capsule slider that thickens while it's being dragged.
/// Built by hand because the notch panel never becomes the key window,
/// and a plain drag gesture works there from the very first click.
struct CapsuleSlider: View {
    /// 0...1
    var value: Double
    var tint: Color = .white
    /// Called continuously while dragging.
    var onChange: ((Double) -> Void)?
    /// Called once when the drag ends.
    var onCommit: ((Double) -> Void)?

    @State private var dragValue: Double?

    var body: some View {
        GeometryReader { proxy in
            let shown = (dragValue ?? value).clamped(to: 0...1)
            let isDragging = dragValue != nil

            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.16))
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, proxy.size.width * shown))
            }
            .frame(height: isDragging ? 7 : 4)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let next = (drag.location.x / max(proxy.size.width, 1)).clamped(to: 0...1)
                        dragValue = next
                        onChange?(next)
                    }
                    .onEnded { drag in
                        let next = (drag.location.x / max(proxy.size.width, 1)).clamped(to: 0...1)
                        onCommit?(next)
                        // Hold the dragged position briefly so the bar doesn't jump back
                        // before the player reports its new position.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            dragValue = nil
                        }
                    }
            )
            .animation(.spring(Motion.press), value: isDragging)
        }
        .frame(height: 14)
    }
}
