import AudioToolbox
import CoreMedia
import VideoToolbox

/// Describes a Matroska track to the system decoders. `nil` means macOS cannot decode it.
extension Matroska {
    func format(of track: Track) -> CMFormatDescription? {
        guard !track.isEncoded else { return nil }
        switch track.kind {
        case .video: return videoFormat(track)
        case .audio: return audioFormat(track)
        default: return nil
        }
    }

    private func videoFormat(_ track: Track) -> CMFormatDescription? {
        guard (1...16384).contains(track.width), (1...16384).contains(track.height) else { return nil }
        let codec: CMVideoCodecType
        let atom: (String, Data)
        switch track.codec {
        case "V_MPEG4/ISO/AVC": (codec, atom) = (kCMVideoCodecType_H264, ("avcC", track.codecPrivate))
        case "V_MPEGH/ISO/HEVC": (codec, atom) = (kCMVideoCodecType_HEVC, ("hvcC", track.codecPrivate))
        case "V_AV1":
            guard VTIsHardwareDecodeSupported(kCMVideoCodecType_AV1) else { return nil }
            (codec, atom) = (kCMVideoCodecType_AV1, ("av1C", track.codecPrivate))
        case "V_VP9":
            VTRegisterSupplementalVideoDecoderIfAvailable(kCMVideoCodecType_VP9)
            guard let config = vp9Configuration(track) else { return nil }
            (codec, atom) = (kCMVideoCodecType_VP9, ("vpcC", config))
        default: return nil
        }
        guard !atom.1.isEmpty else { return nil }

        var extensions: [CFString: Any] = [
            kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms: [atom.0: atom.1] as CFDictionary,
            kCMFormatDescriptionExtension_FullRangeVideo: track.fullRange,
        ]
        // Matroska stores the ITU-T H.273 code points that Core Video also understands.
        if let code = track.primaries.flatMap(Int32.init(exactly:)), code != 2 {
            extensions[kCMFormatDescriptionExtension_ColorPrimaries] =
                CVColorPrimariesGetStringForIntegerCodePoint(code)?.takeUnretainedValue()
        }
        if let code = track.transfer.flatMap(Int32.init(exactly:)), code != 2 {
            extensions[kCMFormatDescriptionExtension_TransferFunction] =
                CVTransferFunctionGetStringForIntegerCodePoint(code)?.takeUnretainedValue()
        }
        if let code = track.matrix.flatMap(Int32.init(exactly:)), code != 2 {
            extensions[kCMFormatDescriptionExtension_YCbCrMatrix] =
                CVYCbCrMatrixGetStringForIntegerCodePoint(code)?.takeUnretainedValue()
        }
        var format: CMFormatDescription?
        CMVideoFormatDescriptionCreate(allocator: nil, codecType: codec, width: Int32(track.width),
                                       height: Int32(track.height), extensions: extensions as CFDictionary,
                                       formatDescriptionOut: &format)
        return format
    }

    /// WebM files rarely carry a VP9 configuration, so it is read from the first frame's header.
    private func vp9Configuration(_ track: Track) -> Data? {
        var reader = packets(of: track)
        guard let frame = reader.next()?.frames.first, frame.count > 4 else { return nil }
        let profile = frame[0] >> 5 & 1 | frame[0] >> 3 & 2
        let depth: UInt8 = profile < 2 ? 8 : (frame[4] & 0x80 == 0 ? 10 : 12)
        // 4:2:0 for the even profiles; odd ones are 4:2:2/4:4:4, which macOS does not decode.
        guard profile % 2 == 0 else { return nil }
        let color = [track.primaries, track.transfer, track.matrix].map { UInt8(clamping: $0 ?? 2) }
        return Data([1, 0, 0, 0, profile, 51, depth << 4 | 1 << 1 | (track.fullRange ? 1 : 0)] + color + [0, 0])
    }

    private func audioFormat(_ track: Track) -> CMFormatDescription? {
        guard (1.0...768_000).contains(track.sampleRate), (1...64).contains(track.channels) else { return nil }
        var stream = AudioStreamBasicDescription()
        stream.mSampleRate = track.sampleRate
        stream.mChannelsPerFrame = UInt32(track.channels)
        var cookie = Data()
        switch track.codec {
        case let codec where codec.hasPrefix("A_AAC"):
            guard !track.codecPrivate.isEmpty, track.codecPrivate.count < 64 else { return nil }
            (stream.mFormatID, stream.mFramesPerPacket) = (kAudioFormatMPEG4AAC, 1024)
            cookie = Self.elementaryStreamDescriptor(track.codecPrivate)
        case "A_AC3": (stream.mFormatID, stream.mFramesPerPacket) = (kAudioFormatAC3, 1536)
        case "A_EAC3": (stream.mFormatID, stream.mFramesPerPacket) = (kAudioFormatEnhancedAC3, 1536)
        case "A_MPEG/L3": (stream.mFormatID, stream.mFramesPerPacket) = (kAudioFormatMPEGLayer3, 1152)
        case "A_FLAC":
            // "fLaC", a 4-byte block header, then STREAMINFO with the minimum and maximum block size.
            let config = track.codecPrivate
            guard config.count >= 42 else { return nil }
            (stream.mFormatID, stream.mFramesPerPacket) = (kAudioFormatFLAC, UInt32(config[10]) << 8 | UInt32(config[11]))
            // Core Audio wants the MP4 "dfLa" box: size, type, version and flags, then the metadata blocks.
            let blocks = Data(config[4..<42])
            cookie = Data([0, 0, 0, UInt8(12 + blocks.count)]) + Data("dfLa".utf8) + Data(count: 4) + blocks
        case "A_OPUS":
            var reader = packets(of: track)
            guard let toc = reader.next()?.frames.first?.first else { return nil }
            (stream.mFormatID, stream.mFramesPerPacket) = (kAudioFormatOpus, Self.opusFrames(toc))
            stream.mSampleRate = 48_000
            cookie = track.codecPrivate
        default: return nil
        }
        var format: CMFormatDescription?
        cookie.withUnsafeBytes { bytes in
            _ = CMAudioFormatDescriptionCreate(allocator: nil, asbd: &stream, layoutSize: 0, layout: nil,
                                               magicCookieSize: bytes.count, magicCookie: bytes.baseAddress,
                                               extensions: nil, formatDescriptionOut: &format)
        }
        return format
    }

    /// Wraps an AudioSpecificConfig in the MPEG-4 descriptor that Core Audio expects.
    private static func elementaryStreamDescriptor(_ config: Data) -> Data {
        let specific = Data([0x05, UInt8(config.count)]) + config
        let decoder = Data([0x04, UInt8(13 + specific.count), 0x40, 0x15] + [UInt8](repeating: 0, count: 11)) + specific
        return Data([0x03, UInt8(3 + decoder.count + 3), 0, 0, 0]) + decoder + Data([0x06, 0x01, 0x02])
    }

    /// Samples per packet at 48 kHz, from the packet's first byte (RFC 6716, section 3.1).
    static func opusFrames(_ toc: UInt8) -> UInt32 {
        let config = Int(toc >> 3)
        let frame: UInt32 = config < 12 ? [480, 960, 1920, 2880][config % 4]
            : config < 16 ? [480, 960][config % 2]
            : [120, 240, 480, 960][config % 4]
        return toc & 3 == 0 ? frame : frame * 2
    }
}
