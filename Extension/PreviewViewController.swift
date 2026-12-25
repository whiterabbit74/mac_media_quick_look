import AVKit
import QuickLookUI
import SwiftUI

final class PreviewViewController: NSViewController, QLPreviewingController {
    private let playerView = AVPlayerView()
    private let detailsWidth: CGFloat = 250

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 1100, height: 480))
        playerView.controlsStyle = .inline
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let info = await MediaInfo.load(url)
        let details = NSHostingView(rootView: DetailsView(info: info))
        details.sizingOptions = []

        let media: NSView
        if info.isPlayable {
            playerView.player = AVPlayer(url: url)
            media = playerView
        } else {
            media = NSHostingView(rootView: ContentUnavailableView(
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

    override func viewDidAppear() {
        super.viewDidAppear()
        playerView.player?.play()
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        playerView.player?.pause()
    }
}
