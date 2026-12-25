import AVFoundation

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

    enum Source: Sendable {
        case system
        case matroska(Matroska)
        case unplayable
    }

    let sections: [Section]
    let source: Source
    /// Displayed size of the main video track, used to fit the preview window.
    var videoSize: CGSize?

    /// File facts come from the file system, so they are available even when the media cannot be parsed.
    static func load(_ url: URL) async -> MediaInfo {
        if let file = try? Matroska(url: url) { return matroska(file, url) }

        let asset = AVURLAsset(url: url)
        var sections: [Section] = []
        var duration: Double?
        var isPlayable = false
        // AVFoundation's per-track estimate for transport streams is off by an order of magnitude.
        let hasBitrate = containerName(url.pathExtension) != "MPEG-TS"
        var videoSize: CGSize?

        do {
            let (time, playable, tracks) = try await asset.load(.duration, .isPlayable, .tracks)
            duration = time.seconds.isFinite ? time.seconds : nil
            isPlayable = playable
            let video = tracks.filter { $0.mediaType == .video }
            let audio = tracks.filter { $0.mediaType == .audio }
            if let (size, transform) = try await video.first?.load(.naturalSize, .preferredTransform) {
                let rotated = size.applying(transform)
                videoSize = CGSize(width: abs(rotated.width), height: abs(rotated.height))
            }
            for (index, track) in video.enumerated() {
                sections.append(Section(title: numbered("Video", index, of: video.count), symbol: "film",
                                        rows: try await videoRows(track, hasBitrate: hasBitrate)))
            }
            for (index, track) in audio.enumerated() {
                sections.append(Section(title: numbered("Audio", index, of: audio.count), symbol: "waveform",
                                        rows: try await audioRows(track, hasBitrate: hasBitrate)))
            }
        } catch {
            sections.append(Section(title: "Media", symbol: "exclamationmark.triangle",
                                    rows: [Row(label: "Error", value: error.localizedDescription)]))
        }

        sections.append(fileSection(url, duration: duration))
        return MediaInfo(sections: sections, source: isPlayable ? .system : .unplayable, videoSize: videoSize)
    }

    // MARK: Matroska

    private static func matroska(_ file: Matroska, _ url: URL) -> MediaInfo {
        let video = file.tracks.filter { $0.kind == .video }
        let audio = file.tracks.filter { $0.kind == .audio }
        let subtitles = file.tracks.filter { $0.kind == .subtitle }
        var sections: [Section] = []

        for (index, track) in video.enumerated() {
            var rows = [
                Row(label: "Codec", value: matroskaCodecName(track.codec)),
                Row(label: "Resolution", value: "\(track.width) × \(track.height)"),
            ]
            if let duration = track.frameDuration, duration > 0 {
                rows.append(Row(label: "Frame rate", value: frameRate(1e9 / Double(duration))))
            }
            let format = file.format(of: track)
            if let depth = track.bitDepth ?? hevcBitDepth(track) { rows.append(Row(label: "Bit depth", value: "\(depth)-bit")) }
            rows += format.map(colorRows) ?? []
            sections.append(Section(title: numbered("Video", index, of: video.count), symbol: "film", rows: rows))
        }
        for (index, track) in audio.enumerated() {
            var rows = [
                Row(label: "Codec", value: matroskaCodecName(track.codec)),
                Row(label: "Channels", value: channels(track.channels)),
                Row(label: "Sample rate", value: sampleRate(track.sampleRate)),
            ]
            if let language = languageName(track.language) { rows.append(Row(label: "Language", value: language)) }
            if let name = track.name { rows.append(Row(label: "Title", value: name)) }
            sections.append(Section(title: numbered("Audio", index, of: audio.count), symbol: "waveform", rows: rows))
        }
        if !subtitles.isEmpty {
            sections.append(Section(title: "Subtitles", symbol: "captions.bubble", rows: subtitles.map { track in
                Row(label: languageName(track.language) ?? track.name ?? "Unknown", value: matroskaCodecName(track.codec))
            }))
        }
        sections.append(fileSection(url, duration: file.duration))
        let isPlayable = video.first.map { file.format(of: $0) != nil } ?? false
        return MediaInfo(sections: sections, source: isPlayable ? .matroska(file) : .unplayable,
                         videoSize: video.first.map { CGSize(width: $0.width, height: $0.height) })
    }

    /// The HEVC configuration record keeps `bitDepthLumaMinus8` in the low bits of byte 17.
    private static func hevcBitDepth(_ track: Matroska.Track) -> Int? {
        guard track.codec == "V_MPEGH/ISO/HEVC", track.codecPrivate.count > 17 else { return nil }
        return Int(track.codecPrivate[17] & 7) + 8
    }

    static func matroskaCodecName(_ id: String) -> String {
        switch id {
        case "V_MPEG4/ISO/AVC": "H.264"
        case "V_MPEGH/ISO/HEVC": "HEVC (H.265)"
        case "V_AV1": "AV1"
        case "V_VP9": "VP9"
        case "V_VP8": "VP8"
        case "V_MPEG4/ISO/ASP", "V_MPEG4/ISO/SP": "MPEG-4 Part 2"
        case "V_MPEG2": "MPEG-2"
        case "V_PRORES": "ProRes"
        case "A_AC3": "AC-3"
        case "A_EAC3": "E-AC-3"
        case "A_MPEG/L3": "MP3"
        case "A_OPUS": "Opus"
        case "A_VORBIS": "Vorbis"
        case "A_FLAC": "FLAC"
        case "A_TRUEHD": "TrueHD"
        case let id where id.hasPrefix("A_AAC"): "AAC"
        case let id where id.hasPrefix("A_DTS"): "DTS"
        case let id where id.hasPrefix("A_PCM"): "PCM"
        case "S_TEXT/UTF8": "SRT"
        case "S_TEXT/ASS", "S_TEXT/SSA": "ASS"
        case "S_TEXT/WEBVTT", "D_WEBVTT/SUBTITLES": "WebVTT"
        case "S_HDMV/PGS": "PGS"
        case "S_VOBSUB": "VobSub"
        default: id
        }
    }

    // MARK: Tracks

    private static func videoRows(_ track: AVAssetTrack, hasBitrate: Bool) async throws -> [Row] {
        let (formats, size, transform, fps, rate) = try await track.load(
            .formatDescriptions, .naturalSize, .preferredTransform, .nominalFrameRate, .estimatedDataRate)
        let displaySize = size.applying(transform)
        var rows = [
            Row(label: "Codec", value: formats.first.map { videoCodecName($0.mediaSubType.rawValue) } ?? "Unknown"),
            Row(label: "Resolution", value: "\(Int(abs(displaySize.width))) × \(Int(abs(displaySize.height)))"),
        ]
        if fps > 0 { rows.append(Row(label: "Frame rate", value: frameRate(Double(fps)))) }
        if hasBitrate, rate > 0 { rows.append(Row(label: "Bitrate", value: bitrate(Double(rate)))) }
        guard let format = formats.first else { return rows }

        if let depth = format.extensions[.bitsPerComponent]?.propertyListRepresentation as? Int {
            rows.append(Row(label: "Bit depth", value: "\(depth)-bit"))
        }
        rows += colorRows(format)
        return rows
    }

    private static func colorRows(_ format: CMFormatDescription) -> [Row] {
        var rows: [Row] = []
        if let primaries = format.extensions[.colorPrimaries]?.propertyListRepresentation as? String {
            rows.append(Row(label: "Color", value: colorName(primaries)))
        }
        if let transfer = format.extensions[.transferFunction]?.propertyListRepresentation as? String,
           let hdr = hdrName(transfer) {
            rows.append(Row(label: "HDR", value: hdr))
        }
        return rows
    }

    private static func audioRows(_ track: AVAssetTrack, hasBitrate: Bool) async throws -> [Row] {
        let (formats, rate, language) = try await track.load(.formatDescriptions, .estimatedDataRate, .languageCode)
        var rows = [
            Row(label: "Codec", value: formats.first.map { audioCodecName($0.mediaSubType.rawValue) } ?? "Unknown")
        ]
        if let stream = formats.first?.audioStreamBasicDescription {
            rows.append(Row(label: "Channels", value: channels(Int(stream.mChannelsPerFrame))))
            rows.append(Row(label: "Sample rate", value: sampleRate(stream.mSampleRate)))
        }
        if hasBitrate, rate > 0 { rows.append(Row(label: "Bitrate", value: bitrate(Double(rate)))) }
        if let language = languageName(language) { rows.append(Row(label: "Language", value: language)) }
        return rows
    }

    private static func fileSection(_ url: URL, duration: Double?) -> Section {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        var rows = [Row(label: "Container", value: containerName(url.pathExtension))]
        if let duration { rows.append(Row(label: "Duration", value: time(duration))) }
        if let size = values?.fileSize {
            rows.append(Row(label: "Size", value: Int64(size).formatted(.byteCount(style: .file))))
        }
        if let duration, duration > 0, let size = values?.fileSize {
            rows.append(Row(label: "Overall bitrate", value: bitrate(Double(size) * 8 / duration)))
        }
        return Section(title: "File", symbol: "doc", rows: rows)
    }

    // MARK: Formatting

    static func numbered(_ title: String, _ index: Int, of count: Int) -> String {
        count > 1 ? "\(title) \(index + 1)" : title
    }

    static func languageName(_ code: String?) -> String? {
        guard let code, code != "und" else { return nil }
        return Locale(identifier: "en").localizedString(forIdentifier: code)
    }

    static func sampleRate(_ hertz: Double) -> String {
        "\((hertz / 1000).formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier: "en_US")))) kHz"
    }

    static func containerName(_ pathExtension: String) -> String {
        switch pathExtension.lowercased() {
        case "mkv": "Matroska"
        case "webm": "WebM"
        case "m4v": "MPEG-4"
        case "ts", "mts", "m2ts": "MPEG-TS"
        case let other: other.uppercased()
        }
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
        case "dvh1", "dvhe": "Dolby Vision"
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
        case "ac-3": "AC-3"
        case "ec-3": "E-AC-3"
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
