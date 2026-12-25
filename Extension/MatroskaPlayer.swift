import AVFoundation
import Observation

/// Plays a demuxed Matroska file through the system decoders.
@MainActor @Observable
final class MatroskaPlayer {
    let duration: Double
    private(set) var time = 0.0
    private(set) var isPlaying = false
    var isMuted = false { didSet { audioRenderer.isMuted = isMuted } }
    let hasAudio: Bool

    @ObservationIgnored let layer = AVSampleBufferDisplayLayer()
    @ObservationIgnored private let audioRenderer = AVSampleBufferAudioRenderer()
    @ObservationIgnored private let synchronizer = AVSampleBufferRenderSynchronizer()
    @ObservationIgnored private var feeds: [Feed] = []
    @ObservationIgnored nonisolated(unsafe) private var observer: Any?

    init?(_ file: Matroska) {
        guard let video = file.tracks.first(where: { $0.kind == .video }),
              let videoFormat = file.format(of: video) else { return nil }
        duration = file.duration ?? 0
        layer.videoGravity = .resizeAspect
        feeds.append(Feed(file: file, track: video, format: videoFormat, renderer: layer.sampleBufferRenderer))
        synchronizer.addRenderer(layer.sampleBufferRenderer)

        // The first track macOS can decode, so a DTS main track falls back to a playable one.
        let audio = file.tracks.lazy.filter { $0.kind == .audio }
            .compactMap { track in file.format(of: track).map { (track, $0) } }.first
        hasAudio = audio != nil
        if let (track, format) = audio {
            feeds.append(Feed(file: file, track: track, format: format, renderer: audioRenderer))
            synchronizer.addRenderer(audioRenderer)
        }
        observer = synchronizer.addPeriodicTimeObserver(
            forInterval: CMTime(value: 1, timescale: 4), queue: .main) { [weak self] now in
                MainActor.assumeIsolated { self?.tick(now.seconds) }
            }
        seek(to: 0)
    }

    func play() {
        if duration > 0, time >= duration { seek(to: 0) }
        isPlaying = true
        synchronizer.rate = 1
    }

    func pause() {
        isPlaying = false
        synchronizer.rate = 0
    }

    func seek(to target: Double) {
        time = target
        synchronizer.setRate(0, time: CMTime(seconds: target, preferredTimescale: 90_000))
        feeds.forEach { $0.start(at: target) }
        if isPlaying { synchronizer.rate = 1 }
    }

    deinit {
        if let observer { synchronizer.removeTimeObserver(observer) }
    }

    private func tick(_ now: Double) {
        guard isPlaying else { return }
        time = duration > 0 ? min(now, duration) : now
        if duration > 0, now >= duration { pause() }
    }
}

/// Pulls the packets of one track and hands them to its renderer whenever it has room.
private final class Feed: @unchecked Sendable { // All mutable state is confined to `queue`.
    private let file: Matroska
    private let track: Matroska.Track
    private let format: CMFormatDescription
    private let renderer: any AVQueuedSampleBufferRendering
    private let queue: DispatchQueue
    private var reader: Matroska.PacketReader
    private var target = 0.0
    private var needsKeyframe = true

    init(file: Matroska, track: Matroska.Track, format: CMFormatDescription,
         renderer: any AVQueuedSampleBufferRendering) {
        (self.file, self.track, self.format, self.renderer) = (file, track, format, renderer)
        queue = DispatchQueue(label: "feed.\(track.number)", qos: .userInitiated)
        reader = file.packets(of: track)
    }

    func start(at time: Double) {
        queue.sync {
            renderer.stopRequestingMediaData()
            renderer.flush()
            reader = file.packets(of: track, from: time)
            target = time
            needsKeyframe = true
            renderer.requestMediaDataWhenReady(on: queue) { [weak self] in self?.fill() }
        }
    }

    private func fill() {
        while renderer.isReadyForMoreMediaData {
            guard let packet = reader.next() else { return renderer.stopRequestingMediaData() }
            if track.kind == .audio {
                if packet.time >= target, let buffer = audioBuffer(packet) { renderer.enqueue(buffer) }
                continue
            }
            // Decoding has to start at a keyframe; frames before the seek target are decoded but not shown.
            if needsKeyframe, !packet.isKeyframe { continue }
            needsKeyframe = false
            if let buffer = videoBuffer(packet) { renderer.enqueue(buffer) }
        }
    }

    private func videoBuffer(_ packet: Matroska.Packet) -> CMSampleBuffer? {
        guard let frame = packet.frames.first, let block = Self.block(frame) else { return nil }
        var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: Self.time(packet.time),
                                        decodeTimeStamp: .invalid)
        var size = frame.count
        var buffer: CMSampleBuffer?
        CMSampleBufferCreateReady(allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: 1,
                                  sampleTimingEntryCount: 1, sampleTimingArray: &timing,
                                  sampleSizeEntryCount: 1, sampleSizeArray: &size, sampleBufferOut: &buffer)
        if let buffer, let list = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: true) {
            let attachments = unsafeBitCast(CFArrayGetValueAtIndex(list, 0), to: CFMutableDictionary.self)
            func set(_ key: CFString) {
                CFDictionarySetValue(attachments, Unmanaged.passUnretained(key).toOpaque(),
                                     Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
            }
            if !packet.isKeyframe { set(kCMSampleAttachmentKey_NotSync) }
            if packet.time < target - 0.05 { set(kCMSampleAttachmentKey_DoNotDisplay) }
        }
        return buffer
    }

    private func audioBuffer(_ packet: Matroska.Packet) -> CMSampleBuffer? {
        guard let block = Self.block(packet.frames.reduce(into: Data()) { $0 += $1 }) else { return nil }
        var offset: Int64 = 0
        let descriptions = packet.frames.map { frame in
            defer { offset += Int64(frame.count) }
            return AudioStreamPacketDescription(mStartOffset: offset, mVariableFramesInPacket: 0,
                                                mDataByteSize: UInt32(frame.count))
        }
        var buffer: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: descriptions.count,
            presentationTimeStamp: Self.time(packet.time), packetDescriptions: descriptions, sampleBufferOut: &buffer)
        return buffer
    }

    private static func time(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 90_000) }

    private static func block(_ data: Data) -> CMBlockBuffer? {
        guard !data.isEmpty else { return nil }
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: data.count,
                                           blockAllocator: nil, customBlockSource: nil, offsetToData: 0,
                                           dataLength: data.count, flags: kCMBlockBufferAssureMemoryNowFlag,
                                           blockBufferOut: &block)
        guard let block else { return nil }
        let status = data.withUnsafeBytes {
            CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block, offsetIntoDestination: 0,
                                          dataLength: data.count)
        }
        return status == noErr ? block : nil
    }
}
