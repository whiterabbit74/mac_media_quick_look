import AVKit
import QuickLookUI
import SwiftUI

final class PreviewViewController: NSViewController, QLPreviewingController {
    private let playerView = AVPlayerView()
    private var matroskaPlayer: MatroskaPlayer?
    private let detailsWidth: CGFloat = 250

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 1100, height: 480))
        playerView.controlsStyle = .inline
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let info = await MediaInfo.load(url)
        if let size = info.videoSize, size.width > 0, size.height > 0 {
            let scale = min(900 / size.width, 620 / size.height)
            preferredContentSize = NSSize(width: max(size.width * scale, 360) + detailsWidth,
                                          height: max(size.height * scale + MatroskaPlayerView.controlsHeight, 440))
        }
        let details = fillingView(DetailsView(info: info))

        let media: NSView
        if case .matroska(let file) = info.source, let player = MatroskaPlayer(file) {
            matroskaPlayer = player
            media = fillingView(MatroskaPlayerView(player: player))
        } else if case .system = info.source {
            playerView.player = AVPlayer(url: url)
            media = playerView
        } else {
            media = fillingView(ContentUnavailableView(
                "Can’t play this video", systemImage: "film",
                description: Text("macOS has no decoder for this format.")))
        }

        for subview in [media, details] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        NSLayoutConstraint.activate([
            media.topAnchor.constraint(equalTo: view.topAnchor),
            media.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            media.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            media.trailingAnchor.constraint(equalTo: details.leadingAnchor),
            details.topAnchor.constraint(equalTo: view.topAnchor),
            details.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            details.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            details.widthAnchor.constraint(equalToConstant: detailsWidth),
        ])
    }

    /// Without this the hosting views would shrink the preview to their ideal size.
    private func fillingView(_ content: some View) -> NSView {
        let view = NSHostingView(rootView: content.frame(maxWidth: .infinity, maxHeight: .infinity))
        view.sizingOptions = []
        return view
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        playerView.player?.play()
        matroskaPlayer?.play()
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        playerView.player?.pause()
        matroskaPlayer?.pause()
    }
}
