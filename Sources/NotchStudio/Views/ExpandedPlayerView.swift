import SwiftUI

/// The open player: artwork, title, progress, transport controls and volume.
struct ExpandedPlayerView: View {
    @ObservedObject var nowPlaying: NowPlayingService
    @ObservedObject var volume: VolumeController
    let topInset: CGFloat

    var body: some View {
        let info = nowPlaying.info

        VStack(spacing: 12) {
            header(info)
            ProgressRow(info: info) { time in
                nowPlaying.seek(to: time)
            }
            HStack(spacing: 0) {
                VolumeRow(volume: volume)
                    .frame(width: 150, alignment: .leading)
                Spacer(minLength: 0)
                TransportControls(isPlaying: info?.isPlaying ?? false, isEnabled: info != nil) { command in
                    nowPlaying.send(command)
                }
                Spacer(minLength: 0)
                Color.clear.frame(width: 150, height: 1)
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, topInset + 8)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private func header(_ info: NowPlayingInfo?) -> some View {
        HStack(spacing: 14) {
            Button {
                nowPlaying.openSourceApp()
            } label: {
                ArtworkView(image: info?.artwork, size: 60, cornerRadius: 12)
                    .shadow(color: (info?.accent ?? .clear).opacity(0.35), radius: 10, y: 3)
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(info == nil)

            VStack(alignment: .leading, spacing: 3) {
                Text(info?.title ?? "Nothing Playing")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(info.map(Self.subtitle) ?? "Play something in Music or Spotify")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                if let source = info?.sourceName, !source.isEmpty {
                    Text(source)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentTransition(.opacity)
            .animation(.spring(Motion.content), value: info?.title)

            WaveformView(isPlaying: info?.isPlaying ?? false, tint: info?.accent ?? .white, barCount: 5, maxHeight: 18)
                .frame(width: 32)
        }
    }

    private static func subtitle(_ info: NowPlayingInfo) -> String {
        [info.artist, info.album].filter { !$0.isEmpty }.joined(separator: " — ")
    }
}

private struct ProgressRow: View {
    let info: NowPlayingInfo?
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let duration = info?.duration ?? 0
            let elapsed = info?.elapsed(at: context.date) ?? 0
            let progress = duration > 0 ? elapsed / duration : 0

            HStack(spacing: 10) {
                Text(info?.elapsed == nil ? "--:--" : elapsed.playbackTimeString)
                    .frame(width: 44, alignment: .trailing)
                CapsuleSlider(value: progress, tint: .white, onCommit: { fraction in
                    guard duration > 0 else { return }
                    onSeek(fraction * duration)
                })
                .disabled(duration <= 0)
                Text(duration > 0 ? "-" + max(duration - elapsed, 0).playbackTimeString : "--:--")
                    .frame(width: 44, alignment: .leading)
            }
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.5))
        }
    }
}

private struct TransportControls: View {
    let isPlaying: Bool
    let isEnabled: Bool
    let send: (MediaCommand) -> Void

    var body: some View {
        HStack(spacing: 26) {
            button("backward.fill", size: 17) { send(.previousTrack) }
            button(isPlaying ? "pause.fill" : "play.fill", size: 24) { send(.togglePlayPause) }
                .contentTransition(.symbolEffect(.replace))
            button("forward.fill", size: 17) { send(.nextTrack) }
        }
        .foregroundStyle(.white)
        .opacity(isEnabled ? 1 : 0.35)
        .disabled(!isEnabled)
    }

    private func button(_ symbol: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .frame(width: 34, height: 30)
        }
        .buttonStyle(PressableButtonStyle())
    }
}

private struct VolumeRow: View {
    @ObservedObject var volume: VolumeController

    var body: some View {
        HStack(spacing: 8) {
            Button {
                volume.setMuted(!volume.isMuted)
            } label: {
                Image(systemName: volume.isMuted || volume.level <= 0.001 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 18)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableButtonStyle())

            CapsuleSlider(
                value: volume.isMuted ? 0 : Double(volume.level),
                tint: .white,
                onChange: { value in
                    if volume.isMuted { volume.setMuted(false) }
                    volume.setLevel(Float(value))
                }
            )
            .frame(width: 96)
        }
        .disabled(!volume.isAvailable)
    }
}
