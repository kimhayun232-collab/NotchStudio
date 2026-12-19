import SwiftUI

/// Volume / brightness indicator: icon on the left of the notch, level bar and number on the right.
struct HUDView: View {
    let hud: HUDState
    let wing: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: hud.symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: wing)

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                LevelBar(level: hud.percent == 0 ? 0 : hud.level)
                    .frame(width: 54, height: 5)
                Text("\(hud.percent)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .contentTransition(.numericText(value: Double(hud.percent)))
                    .frame(width: 26, alignment: .trailing)
            }
            .frame(width: wing)
        }
    }
}

private struct LevelBar: View {
    let level: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.22))
                Capsule()
                    .fill(Color.white)
                    .frame(width: max(proxy.size.height, proxy.size.width * level))
                    .opacity(level > 0 ? 1 : 0)
            }
        }
    }
}
