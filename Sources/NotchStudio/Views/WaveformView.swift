import SwiftUI

/// A small animated equaliser. It moves while music plays and settles flat when paused.
///
/// The bars are decorative: they are driven by layered sine waves, not by the actual
/// audio signal (reading system audio would need screen-recording permission).
struct WaveformView: View {
    var isPlaying: Bool
    var tint: Color
    var barCount = 4
    var maxHeight: CGFloat = 14

    private static let speeds: [Double] = [5.3, 7.1, 6.2, 8.3, 5.8]
    private static let phases: [Double] = [0, 1.4, 2.7, 0.8, 2.2]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isPlaying)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2.5) {
                ForEach(0..<barCount, id: \.self) { index in
                    Capsule()
                        .fill(tint)
                        .frame(width: 3, height: barHeight(index: index, time: time))
                }
            }
            .frame(height: maxHeight)
        }
        .animation(.spring(Motion.standard), value: isPlaying)
    }

    private func barHeight(index: Int, time: Double) -> CGFloat {
        let minHeight: CGFloat = 3
        guard isPlaying else { return minHeight }
        let speed = Self.speeds[index % Self.speeds.count]
        let phase = Self.phases[index % Self.phases.count]
        let wave = (sin(time * speed + phase) + sin(time * speed * 0.57 + phase * 1.9)) / 2
        return minHeight + CGFloat((wave + 1) / 2) * (maxHeight - minHeight)
    }
}
