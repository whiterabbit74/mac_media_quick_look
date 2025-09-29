import Cocoa
import QuickLookUI

class PreviewViewController: NSViewController, QLPreviewingController {
    
    private let playerHost = PlayerHostView()
    private let metadataPane = MetadataPane()
    private var splitView: NSSplitView!
    
    override func loadView() {
        splitView = NSSplitView()
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        
        // Add player view to left pane
        let playerContainer = NSView()
        playerContainer.addSubview(playerHost)
        playerHost.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            playerHost.topAnchor.constraint(equalTo: playerContainer.topAnchor),
            playerHost.leadingAnchor.constraint(equalTo: playerContainer.leadingAnchor),
            playerHost.trailingAnchor.constraint(equalTo: playerContainer.trailingAnchor),
            playerHost.bottomAnchor.constraint(equalTo: playerContainer.bottomAnchor)
        ])
        
        // Add metadata view to right pane
        let metadataContainer = NSScrollView()
        metadataContainer.documentView = metadataPane
        metadataContainer.hasVerticalScroller = true
        metadataContainer.hasHorizontalScroller = false
        metadataContainer.autohidesScrollers = true
        
        splitView.addArrangedSubview(playerContainer)
        splitView.addArrangedSubview(metadataContainer)
        
        // Set default split position (70% player, 30% metadata)
        splitView.setPosition(0.7, ofDividerAt: 0)
        
        self.view = splitView
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Set minimum pane sizes
        playerHost.widthAnchor.constraint(greaterThanOrEqualToConstant: 400).isActive = true
        metadataPane.widthAnchor.constraint(greaterThanOrEqualToConstant: 250).isActive = true
    }
    
    // MARK: - QLPreviewingController
    
    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        Task { @MainActor in
            do {
                // Show skeleton metadata while loading
                metadataPane.showSkeletonState()
                
                // Load player and start metadata extraction in parallel
                async let playerLoad: Void = playerHost.load(url)
                async let metadataLoad: MediaInfo = MediaProbe.probe(url)
                
                try await playerLoad
                let mediaInfo = try await metadataLoad
                
                // Update UI with extracted metadata
                metadataPane.render(mediaInfo)
                
                handler(nil)
            } catch {
                // Show error state but don't block Quick Look
                metadataPane.renderError(error)
                playerHost.showErrorState("Unable to load video")
                handler(nil)
            }
        }
    }
}

// MARK: - NSSplitViewDelegate

extension PreviewViewController: NSSplitViewDelegate {
    
    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        return 400 // Minimum player width
    }
    
    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        return splitView.bounds.width - 250 // Minimum metadata width
    }
}