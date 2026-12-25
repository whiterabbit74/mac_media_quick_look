import AVFoundation
import UniformTypeIdentifiers

/// Everything the details pane shows, already formatted for display.
struct MediaInfo: Sendable {
    struct Row: Hashable, Sendable {
        let label: String
        let value: String
    }

    struct Section: Hashable, Sendable {
        let title: String
        let symbol: String
        let rows: [Row]
    }

    let sections: [Section]
    let isPlayable: Bool

    /// File facts come from the file system, so they are available even when the media cannot be parsed.
    static func load(_ url: URL) async -> MediaInfo {
        let asset = AVURLAsset(url: url)
        var sections: [Section] = []
        var duration: Double?
        var isPlayable = false

        do {
            let (time, playable, tracks) = try await asset.load(.duration, .isPlayable, .tracks)
            duration = time.seconds.isFinite ? time.seconds : nil
            isPlayable = playable
            let video = tracks.filter { $0.mediaType == .video }
            let audio = tracks.filter { $0.mediaType == .audio }
            for (index, track) in video.enumerated() {
                sections.append(Section(title: numbered("Video", index, of: video.count), symbol: "film",
                                        rows: try await videoRows(track)))
            }
            for (index, track) in audio.enumerated() {
                sections.append(Section(title: numbered("Audio", index, of: audio.count), symbol: "waveform",
                                        rows: try await audioRows(track)))
            }
        } catch {
            sections.append(Section(title: "Media", symbol: "exclamationmark.triangle",
                                    rows: [Row(label: "Error", value: error.localizedDescription)]))
        }

        sections.append(fileSection(url, duration: duration))
        return MediaInfo(sections: sections, isPlayable: isPlayable)
    }

    // MARK: Tracks

    private static func videoRows(_ track: AVAssetTrack) async throws -> [Row] {
        let (formats, size, transform, fps, rate) = try await track.load(
            .formatDescriptions, .naturalSize, .preferredTransform, .nominalFrameRate, .estimatedDataRate)
        let displaySize = size.applying(transform)
        var rows = [
            Row(label: "Codec", value: formats.first.map { videoCodecName($0.mediaSubType.rawValue) } ?? "Unknown"),
            Row(label: "Resolution", value: "\(Int(abs(displaySize.width))) × \(Int(abs(displaySize.height)))"),
        ]
        if fps > 0 { rows.append(Row(label: "Frame rate", value: frameRate(Double(fps)))) }
        if rate > 0 { rows.append(Row(label: "Bitrate", value: bitrate(Double(rate)))) }
        guard let format = formats.first else { return rows }

        if let depth = format.extensions[.bitsPerComponent]?.propertyListRepresentation as? Int {
            rows.append(Row(label: "Bit depth", value: "\(depth)-bit"))
        }
        if let primaries = format.extensions[.colorPrimaries]?.propertyListRepresentation as? String {
            rows.append(Row(label: "Color", value: colorName(primaries)))
        }
        if let transfer = format.extensions[.transferFunction]?.propertyListRepresentation as? String,
           let hdr = hdrName(transfer) {
            rows.append(Row(label: "HDR", value: hdr))
        }
        return rows
    }

    private static func audioRows(_ track: AVAssetTrack) async throws -> [Row] {
        let (formats, rate, language) = try await track.load(.formatDescriptions, .estimatedDataRate, .languageCode)
        var rows = [
            Row(label: "Codec", value: formats.first.map { audioCodecName($0.mediaSubType.rawValue) } ?? "Unknown")
        ]
        if let stream = formats.first?.audioStreamBasicDescription {
            rows.append(Row(label: "Channels", value: channels(Int(stream.mChannelsPerFrame))))
            rows.append(Row(label: "Sample rate", value: "\((stream.mSampleRate / 1000).formatted()) kHz"))
        }
        if rate > 0 { rows.append(Row(label: "Bitrate", value: bitrate(Double(rate)))) }
        if let language, language != "und",
           let name = Locale(identifier: "en").localizedString(forLanguageCode: language) {
            rows.append(Row(label: "Language", value: name))
        }
        return rows
    }

    private static func fileSection(_ url: URL, duration: Double?) -> Section {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
        var rows = [Row(label: "Container", value: values?.contentType?.localizedDescription ?? url.pathExtension.uppercased())]
        if let duration { rows.append(Row(label: "Duration", value: time(duration))) }
        if let size = values?.fileSize {
            rows.append(Row(label: "Size", value: Int64(size).formatted(.byteCount(style: .file))))
        }
        return Section(title: "File", symbol: "doc", rows: rows)
    }

    // MARK: Formatting

    static func numbered(_ title: String, _ index: Int, of count: Int) -> String {
        count > 1 ? "\(title) \(index + 1)" : title
    }

    static func frameRate(_ fps: Double) -> String {
        let rounded = (fps * 1000).rounded() / 1000
        return "\(rounded.formatted(.number.precision(.fractionLength(0...3)).locale(Locale(identifier: "en_US")))) fps"
    }

    static func bitrate(_ bitsPerSecond: Double) -> String {
        bitsPerSecond >= 1_000_000
            ? String(format: "%.1f Mbps", bitsPerSecond / 1_000_000)
            : String(format: "%.0f kbps", bitsPerSecond / 1_000)
    }

    static func time(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        let (h, m, s) = (total / 3600, total / 60 % 60, total % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    static func channels(_ count: Int) -> String {
        switch count {
        case 1: "Mono"
        case 2: "Stereo"
        case 6: "5.1"
        case 8: "7.1"
        default: "\(count)"
        }
    }

    static func videoCodecName(_ code: FourCharCode) -> String {
        switch fourCC(code) {
        case "avc1", "avc3": "H.264"
        case "hvc1", "hev1": "HEVC (H.265)"
        case "dvh1", "dvhe": "HEVC, Dolby Vision"
        case "av01": "AV1"
        case "vp09": "VP9"
        case "mp4v": "MPEG-4 Part 2"
        case "mp2v", "mpg2": "MPEG-2"
        case "jpeg", "mjpg": "Motion JPEG"
        case "apco": "ProRes 422 Proxy"
        case "apcs": "ProRes 422 LT"
        case "apcn": "ProRes 422"
        case "apch": "ProRes 422 HQ"
        case "ap4h": "ProRes 4444"
        case "ap4x": "ProRes 4444 XQ"
        case "aprn", "aprh": "ProRes RAW"
        case let other: other
        }
    }

    static func audioCodecName(_ code: FourCharCode) -> String {
        switch fourCC(code) {
        case "aac", "mp4a": "AAC"
        case "aach": "HE-AAC"
        case "aacp": "HE-AAC v2"
        case "ac-3": "Dolby Digital (AC-3)"
        case "ec-3": "Dolby Digital Plus (E-AC-3)"
        case ".mp3": "MP3"
        case "alac": "Apple Lossless"
        case "flac": "FLAC"
        case "opus": "Opus"
        case "lpcm": "PCM"
        case let other: other
        }
    }

    static func colorName(_ primaries: String) -> String {
        switch primaries {
        case AVVideoColorPrimaries_ITU_R_709_2: "BT.709"
        case AVVideoColorPrimaries_ITU_R_2020: "BT.2020"
        case AVVideoColorPrimaries_P3_D65: "Display P3"
        case AVVideoColorPrimaries_SMPTE_C: "SMPTE C"
        case AVVideoColorPrimaries_EBU_3213: "EBU 3213"
        default: primaries
        }
    }

    static func hdrName(_ transfer: String) -> String? {
        switch transfer {
        case AVVideoTransferFunction_SMPTE_ST_2084_PQ: "PQ"
        case AVVideoTransferFunction_ITU_R_2100_HLG: "HLG"
        default: nil
        }
    }

    private static func fourCC(_ code: FourCharCode) -> String {
        let bytes = [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: code >> $0) }
        return String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespaces)
    }
}
