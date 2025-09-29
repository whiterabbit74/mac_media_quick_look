import Cocoa
import AVFoundation
import AVKit

class PlayerHostView: NSView {
    
    private var playerView: NSView?
    private var controlsContainer: NSView?
    private var playButton: NSButton?
    private var timeSlider: NSSlider?
    private var timeLabel: NSTextField?
    private var volumeSlider: NSSlider?
    private var errorLabel: NSTextField?
    
    // AVKit components (fallback)
    private var avPlayerView: AVPlayerView?
    private var avPlayer: AVPlayer?
    
    // VLCKit would be used here in real implementation
    // private var vlcMediaPlayer: VLCMediaPlayer?
    // private var vlcVideoView: VLCVideoView?
    
    private var isPlaying = false
    private var duration: TimeInterval = 0
    private var currentTime: TimeInterval = 0
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        
        setupControls()
        setupConstraints()
    }
    
    private func setupControls() {
        // Main player area
        let playerContainer = NSView()
        playerContainer.wantsLayer = true
        playerContainer.layer?.backgroundColor = NSColor.black.cgColor
        addSubview(playerContainer)
        self.playerView = playerContainer
        
        // Controls container
        let controls = NSView()
        controls.wantsLayer = true
        controls.layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.9).cgColor
        addSubview(controls)
        self.controlsContainer = controls
        
        // Play/Pause button
        let playBtn = NSButton()
        playBtn.title = "▶"
        playBtn.font = NSFont.systemFont(ofSize: 16)
        playBtn.isBordered = false
        playBtn.target = self
        playBtn.action = #selector(togglePlayback)
        controls.addSubview(playBtn)
        self.playButton = playBtn
        
        // Time slider
        let slider = NSSlider()
        slider.minValue = 0
        slider.maxValue = 100
        slider.doubleValue = 0
        slider.target = self
        slider.action = #selector(seekToTime)
        controls.addSubview(slider)
        self.timeSlider = slider
        
        // Time label
        let timeText = NSTextField(labelWithString: "00:00 / 00:00")
        timeText.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        timeText.textColor = .labelColor
        controls.addSubview(timeText)
        self.timeLabel = timeText
        
        // Volume slider
        let volumeSlider = NSSlider()
        volumeSlider.minValue = 0
        volumeSlider.maxValue = 100
        volumeSlider.doubleValue = 80
        volumeSlider.target = self
        volumeSlider.action = #selector(adjustVolume)
        controls.addSubview(volumeSlider)
        self.volumeSlider = volumeSlider
        
        // Error label (initially hidden)
        let errorText = NSTextField(labelWithString: "")
        errorText.font = NSFont.systemFont(ofSize: 14)
        errorText.textColor = .systemRed
        errorText.alignment = .center
        errorText.isHidden = true
        addSubview(errorText)
        self.errorLabel = errorText
    }
    
    private func setupConstraints() {
        guard let playerView = playerView,
              let controlsContainer = controlsContainer,
              let playButton = playButton,
              let timeSlider = timeSlider,
              let timeLabel = timeLabel,
              let volumeSlider = volumeSlider,
              let errorLabel = errorLabel else { return }
        
        [playerView, controlsContainer, playButton, timeSlider, timeLabel, volumeSlider, errorLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        NSLayoutConstraint.activate([
            // Player view
            playerView.topAnchor.constraint(equalTo: topAnchor),
            playerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            playerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            playerView.bottomAnchor.constraint(equalTo: controlsContainer.topAnchor),
            
            // Controls container
            controlsContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            controlsContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            controlsContainer.bottomAnchor.constraint(equalTo: bottomAnchor),
            controlsContainer.heightAnchor.constraint(equalToConstant: 44),
            
            // Play button
            playButton.leadingAnchor.constraint(equalTo: controlsContainer.leadingAnchor, constant: 8),
            playButton.centerYAnchor.constraint(equalTo: controlsContainer.centerYAnchor),
            playButton.widthAnchor.constraint(equalToConstant: 30),
            
            // Time slider
            timeSlider.leadingAnchor.constraint(equalTo: playButton.trailingAnchor, constant: 8),
            timeSlider.centerYAnchor.constraint(equalTo: controlsContainer.centerYAnchor),
            timeSlider.trailingAnchor.constraint(equalTo: timeLabel.leadingAnchor, constant: -8),
            
            // Time label
            timeLabel.centerYAnchor.constraint(equalTo: controlsContainer.centerYAnchor),
            timeLabel.trailingAnchor.constraint(equalTo: volumeSlider.leadingAnchor, constant: -8),
            timeLabel.widthAnchor.constraint(equalToConstant: 100),
            
            // Volume slider
            volumeSlider.centerYAnchor.constraint(equalTo: controlsContainer.centerYAnchor),
            volumeSlider.trailingAnchor.constraint(equalTo: controlsContainer.trailingAnchor, constant: -8),
            volumeSlider.widthAnchor.constraint(equalToConstant: 80),
            
            // Error label
            errorLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            errorLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            errorLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 20),
            errorLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20)
        ])
    }
    
    // MARK: - Public Interface
    
    func load(_ url: URL) async throws {
        await MainActor.run {
            errorLabel?.isHidden = true
        }
        
        // In real implementation, this would use VLCKit
        // For now, use AVKit as fallback
        try await loadWithAVKit(url)
    }
    
    func showErrorState(_ message: String) {
        DispatchQueue.main.async {
            self.errorLabel?.stringValue = message
            self.errorLabel?.isHidden = false
            self.controlsContainer?.isHidden = true
        }
    }
    
    // MARK: - Private Implementation
    
    private func loadWithAVKit(_ url: URL) async throws {
        await MainActor.run {
            // Create AVPlayerView
            let playerView = AVPlayerView()
            playerView.controlsStyle = .none
            
            // Create player
            let player = AVPlayer(url: url)
            playerView.player = player
            
            // Add to our container
            if let container = self.playerView {
                container.subviews.forEach { $0.removeFromSuperview() }
                container.addSubview(playerView)
                playerView.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    playerView.topAnchor.constraint(equalTo: container.topAnchor),
                    playerView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                    playerView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                    playerView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
                ])
            }
            
            self.avPlayerView = playerView
            self.avPlayer = player
            
            // Observe player status
            self.observePlayerStatus()
        }
    }
    
    private func observePlayerStatus() {
        guard let player = avPlayer else { return }
        
        // Observe ready to play
        player.addObserver(self, forKeyPath: "status", options: [.new], context: nil)
        
        // Observe duration
        if let currentItem = player.currentItem {
            currentItem.addObserver(self, forKeyPath: "duration", options: [.new], context: nil)
        }
    }
    
    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey : Any]?, context: UnsafeMutableRawPointer?) {
        DispatchQueue.main.async {
            if keyPath == "status", let player = object as? AVPlayer {
                if player.status == .readyToPlay {
                    // Player is ready
                    self.controlsContainer?.isHidden = false
                }
            } else if keyPath == "duration", let item = object as? AVPlayerItem {
                let duration = CMTimeGetSeconds(item.duration)
                if !duration.isNaN && !duration.isInfinite {
                    self.duration = duration
                    self.updateTimeLabel()
                }
            }
        }
    }
    
    // MARK: - Control Actions
    
    @objc private func togglePlayback() {
        guard let player = avPlayer else { return }
        
        if isPlaying {
            player.pause()
            playButton?.title = "▶"
        } else {
            player.play()
            playButton?.title = "⏸"
        }
        isPlaying.toggle()
    }
    
    @objc private func seekToTime() {
        guard let player = avPlayer, let slider = timeSlider else { return }
        
        let targetTime = duration * (slider.doubleValue / 100.0)
        let cmTime = CMTime(seconds: targetTime, preferredTimescale: 600)
        player.seek(to: cmTime)
    }
    
    @objc private func adjustVolume() {
        guard let player = avPlayer, let slider = volumeSlider else { return }
        
        player.volume = Float(slider.doubleValue / 100.0)
    }
    
    private func updateTimeLabel() {
        let currentTimeStr = formatTime(currentTime)
        let durationStr = formatTime(duration)
        timeLabel?.stringValue = "\\(currentTimeStr) / \\(durationStr)"
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    deinit {
        avPlayer?.removeObserver(self, forKeyPath: "status")
        avPlayer?.currentItem?.removeObserver(self, forKeyPath: "duration")
    }
}