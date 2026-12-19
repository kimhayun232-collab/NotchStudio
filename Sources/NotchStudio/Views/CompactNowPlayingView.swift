import SwiftUI

/// While music plays: artwork on the left of the notch, a moving waveform on the right.
struct CompactNowPlayingView: View {
    let info: NowPlayingInfo
    let wing: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            ArtworkView(image: info.artwork, size: 22, cornerRadius: 6)
                .frame(width: wing)

            Spacer(minLength: 0)

            WaveformView(isPlaying: info.isPlaying, tint: info.accent, barCount: 4, maxHeight: 14)
                .frame(width: wing)
        }
    }
}
