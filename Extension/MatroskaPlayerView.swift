import SwiftUI

struct MatroskaPlayerView: View {
    static let controlsHeight: CGFloat = 40
    let player: MatroskaPlayer

    var body: some View {
        VStack(spacing: 0) {
            VideoSurface(layer: player.layer)
                .background(.black)
                .accessibilityLabel("Video")
            HStack(spacing: 12) {
                Button {
                    player.isPlaying ? player.pause() : player.play()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").frame(width: 16)
                }
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                Text(MediaInfo.time(player.time))
                Slider(value: Binding { player.time } set: { player.seek(to: $0) },
                       in: 0...max(player.duration, 1))
                    .controlSize(.small)
                    .disabled(player.duration == 0)
                    .accessibilityLabel("Position")
                Text(MediaInfo.time(player.duration))
                if player.hasAudio {
                    Button { player.isMuted.toggle() } label: {
                        Image(systemName: player.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill").frame(width: 20)
                    }
                    .accessibilityLabel(player.isMuted ? "Unmute" : "Mute")
                }
            }
            .buttonStyle(.plain)
            .font(.callout)
            .monospacedDigit()
            .padding(.horizontal, 16)
            .frame(height: Self.controlsHeight)
        }
    }
}

private struct VideoSurface: NSViewRepresentable {
    let layer: CALayer

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
