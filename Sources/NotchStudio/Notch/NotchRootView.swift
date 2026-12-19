import SwiftUI

/// Everything drawn in the notch panel. The notch hangs from the top centre of the panel;
/// the rest of the panel is transparent.
struct NotchRootView: View {
    @ObservedObject var viewModel: NotchViewModel

    var body: some View {
        let size = viewModel.shapeSize
        let progress = viewModel.expansion.clamped(to: 0...1)
        let shape = NotchShape(earRadius: viewModel.earRadius, bottomRadius: viewModel.bottomRadius)

        ZStack(alignment: .top) {
            shape
                .fill(Color.black)
                .shadow(color: .black.opacity(0.45 * progress), radius: 18, y: 8)

            ZStack(alignment: .top) {
                CompactContentView(viewModel: viewModel)
                    .opacity(max(0, 1 - progress * 3))
                    .allowsHitTesting(progress < 0.2)

                ExpandedPlayerView(
                    nowPlaying: viewModel.nowPlaying,
                    volume: viewModel.volume,
                    topInset: viewModel.geometry.notchSize.height
                )
                .frame(width: viewModel.expandedSize.width, height: viewModel.expandedSize.height)
                .scaleEffect(0.94 + 0.06 * progress, anchor: .top)
                .opacity(((progress - 0.35) / 0.55).clamped(to: 0...1))
                .allowsHitTesting(progress > 0.6)
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .clipShape(shape)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(shape)
        .onTapGesture {
            viewModel.tappedNotch()
        }
        .opacity(viewModel.shapeOpacity)
        .animation(.spring(Motion.content), value: viewModel.shapeOpacity)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// The closed notch's content: indicator, playing music, or nothing.
private struct CompactContentView: View {
    @ObservedObject var viewModel: NotchViewModel

    var body: some View {
        let notch = viewModel.geometry.notchSize

        ZStack {
            switch viewModel.compactContent {
            case .hud:
                if let hud = viewModel.hud {
                    HUDView(hud: hud, wing: NotchMetrics.hudWing)
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                }
            case .music:
                if let info = viewModel.nowPlayingInfo {
                    CompactNowPlayingView(info: info, wing: NotchMetrics.musicWing)
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                }
            case .idle:
                Color.clear
            }
        }
        .padding(.horizontal, NotchMetrics.closedEarRadius)
        .frame(height: notch.height)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
