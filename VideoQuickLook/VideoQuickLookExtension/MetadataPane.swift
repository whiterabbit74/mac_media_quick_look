import Cocoa

class MetadataPane: NSView {
    
    private var stackView: NSStackView!
    private var videoSection: MetadataSection!
    private var audioSection: MetadataSection!
    private var fileSection: MetadataSection!
    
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
        layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        
        stackView = NSStackView()
        stackView.orientation = .vertical
        stackView.spacing = 16
        stackView.alignment = .leading
        stackView.distribution = .fill
        
        // Create sections
        videoSection = MetadataSection(title: "Video")
        audioSection = MetadataSection(title: "Audio")
        fileSection = MetadataSection(title: "File")
        
        stackView.addArrangedSubview(videoSection)
        stackView.addArrangedSubview(audioSection)
        stackView.addArrangedSubview(fileSection)
        
        addSubview(stackView)
        
        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stackView.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -16)
        ])
    }
    
    func showSkeletonState() {
        videoSection.showSkeleton([
            "Codec": "—",
            "Resolution": "—",
            "Frame Rate": "—",
            "Bitrate": "—"
        ])
        
        audioSection.showSkeleton([
            "Codec": "—",
            "Channels": "—",
            "Sample Rate": "—",
            "Bitrate": "—"
        ])
        
        fileSection.showSkeleton([
            "Container": "—",
            "Duration": "—",
            "File Size": "—"
        ])
    }
    
    func render(_ mediaInfo: MediaInfo) {
        // Video metadata
        var videoData: [String: String] = [:]
        if let videoTrack = mediaInfo.videoTracks.first {
            videoData["Codec"] = videoTrack.codecName
            videoData["Resolution"] = "\\(videoTrack.width) × \\(videoTrack.height)"
            
            if let fps = videoTrack.frameRate {
                if fps.truncatingRemainder(dividingBy: 1) == 0 {
                    videoData["Frame Rate"] = "\\(Int(fps)) fps"
                } else {
                    videoData["Frame Rate"] = "≈ \\(String(format: "%.2f", fps)) fps"
                }
            } else {
                videoData["Frame Rate"] = "—"
            }
            
            if let bitrate = videoTrack.bitrate {
                videoData["Bitrate"] = formatBitrate(bitrate)
            } else {
                videoData["Bitrate"] = "—"
            }
            
            if let pixelFormat = videoTrack.pixelFormat {
                videoData["Pixel Format"] = pixelFormat
            }
            
            if let colorSpace = videoTrack.colorSpace {
                videoData["Color Space"] = colorSpace
            }
        }
        videoSection.render(videoData)
        
        // Audio metadata
        var audioData: [String: String] = [:]
        if let audioTrack = mediaInfo.audioTracks.first {
            audioData["Codec"] = audioTrack.codecName
            audioData["Channels"] = "\\(audioTrack.channels)"
            audioData["Sample Rate"] = "\\(audioTrack.sampleRate) Hz"
            
            if let bitrate = audioTrack.bitrate {
                audioData["Bitrate"] = formatBitrate(bitrate)
            } else {
                audioData["Bitrate"] = "—"
            }
            
            if let channelLayout = audioTrack.channelLayout {
                audioData["Channel Layout"] = channelLayout
            }
        }
        audioSection.render(audioData)
        
        // File metadata
        var fileData: [String: String] = [:]
        fileData["Container"] = mediaInfo.containerFormat
        fileData["Duration"] = formatDuration(mediaInfo.duration)
        fileData["File Size"] = formatFileSize(mediaInfo.fileSize)
        fileData["Path"] = mediaInfo.filePath
        
        fileSection.render(fileData)
    }
    
    func renderError(_ error: Error) {
        let errorData = ["Error": error.localizedDescription]
        videoSection.render([:])
        audioSection.render([:])
        fileSection.render(errorData)
    }
    
    private func formatBitrate(_ bitrate: Int) -> String {
        if bitrate >= 1_000_000 {
            return "\\(String(format: "%.1f", Double(bitrate) / 1_000_000)) Mbps"
        } else if bitrate >= 1_000 {
            return "\\(String(format: "%.0f", Double(bitrate) / 1_000)) kbps"
        } else {
            return "\\(bitrate) bps"
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        let seconds = Int(duration) % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    private func formatFileSize(_ size: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useAll]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
}

// MARK: - MetadataSection

class MetadataSection: NSView {
    
    private let titleLabel: NSTextField
    private let stackView: NSStackView
    
    init(title: String) {
        titleLabel = NSTextField(labelWithString: title)
        stackView = NSStackView()
        
        super.init(frame: .zero)
        
        setupUI()
        titleLabel.stringValue = title
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        titleLabel.font = NSFont.boldSystemFont(ofSize: 14)
        titleLabel.textColor = .labelColor
        
        stackView.orientation = .vertical
        stackView.spacing = 4
        stackView.alignment = .leading
        
        addSubview(titleLabel)
        addSubview(stackView)
        
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        stackView.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            
            stackView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }
    
    func showSkeleton(_ placeholders: [String: String]) {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        for (key, value) in placeholders {
            let row = createMetadataRow(key: key, value: value, isPlaceholder: true)
            stackView.addArrangedSubview(row)
        }
    }
    
    func render(_ data: [String: String]) {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        for (key, value) in data.sorted(by: { $0.key < $1.key }) {
            let row = createMetadataRow(key: key, value: value, isPlaceholder: false)
            stackView.addArrangedSubview(row)
        }
    }
    
    private func createMetadataRow(key: String, value: String, isPlaceholder: Bool) -> NSView {
        let container = NSView()
        
        let keyLabel = NSTextField(labelWithString: "\\(key):")
        keyLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        keyLabel.textColor = .secondaryLabelColor
        
        let valueLabel = NSTextField(labelWithString: value)
        valueLabel.font = NSFont.systemFont(ofSize: 12)
        valueLabel.textColor = isPlaceholder ? .tertiaryLabelColor : .labelColor
        valueLabel.lineBreakMode = .byTruncatingTail
        
        container.addSubview(keyLabel)
        container.addSubview(valueLabel)
        
        keyLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            keyLabel.topAnchor.constraint(equalTo: container.topAnchor),
            keyLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            keyLabel.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            keyLabel.widthAnchor.constraint(equalToConstant: 100),
            
            valueLabel.topAnchor.constraint(equalTo: container.topAnchor),
            valueLabel.leadingAnchor.constraint(equalTo: keyLabel.trailingAnchor, constant: 8),
            valueLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            valueLabel.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        
        return container
    }
}