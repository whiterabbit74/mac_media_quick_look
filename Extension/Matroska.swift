import Foundation

/// A minimal Matroska/WebM demuxer: enough to list the tracks and walk their packets.
/// Files are untrusted, so every read is bounds-checked and a malformed element ends the walk.
struct Matroska: Sendable {
    struct Track: Sendable {
        enum Kind: UInt64, Sendable { case video = 1, audio = 2, subtitle = 17 }

        var number: UInt64 = 0
        var kind: Kind?
        var codec = ""
        var codecPrivate = Data()
        var name: String?
        var language: String?
        /// Nanoseconds per frame.
        var frameDuration: UInt64?
        var width = 0
        var height = 0
        var displayWidth: Int?
        var displayHeight: Int?
        var bitDepth: Int?
        var matrix: Int?
        var fullRange = false
        var transfer: Int?
        var primaries: Int?
        var sampleRate = 8000.0
        var channels = 1
        /// Bytes removed from the start of every frame by header-stripping compression.
        var strippedHeader = Data()
        /// Encrypted, or compressed with something other than header stripping.
        var isEncoded = false
    }

    struct Packet {
        let time: Double
        let isKeyframe: Bool
        let frames: [Data]
    }

    enum ParseError: LocalizedError {
        case notMatroska
        var errorDescription: String? { "The file is damaged or is not a Matroska video." }
    }

    private struct Cue { let time: Double; let offset: Int }

    private(set) var duration: Double?
    private(set) var tracks: [Track] = []
    private let data: Data
    private var timestampScale = 1_000_000.0
    private var firstCluster: Int?
    private var cues: [Cue] = []

    init(url: URL) throws {
        // Mapped, so a 50 GB file costs only the pages that are actually played.
        try self.init(data: Data(contentsOf: url, options: .alwaysMapped))
    }

    init(data: Data) throws {
        self.data = data
        guard let header = EBMLElement(data, at: 0, end: data.count), header.id == 0x1A45_DFA3,
              let segment = EBMLElement(data, at: header.end, end: data.count), segment.id == 0x1853_8067
        else { throw ParseError.notMatroska }

        var ticks: Double?
        var cuesOffset: Int?
        scan: for element in Children(data, segment) {
            switch element.id {
            case 0x114D_9B74: // SeekHead
                for seek in Children(data, element) {
                    let fields = Array(Children(data, seek))
                    guard fields.first(where: { $0.id == 0x53AB })?.uint(data) == 0x1C53_BB6B,
                          let position = fields.first(where: { $0.id == 0x53AC })?.uint(data),
                          position < UInt64(data.count) else { continue }
                    cuesOffset = segment.start + Int(position)
                }
            case 0x1549_A966: // Info
                for field in Children(data, element) {
                    if field.id == 0x2AD7B1 { timestampScale = Double(field.uint(data)) }
                    if field.id == 0x4489 { ticks = field.float(data) }
                }
            case 0x1654_AE6B: // Tracks
                tracks = Children(data, element).filter { $0.id == 0xAE }.map { Self.track(data, $0) }
            case 0x1C53_BB6B:
                cuesOffset = element.header
            case 0x1F43_B675:
                firstCluster = element.header
                break scan
            default: break
            }
        }
        let seconds = timestampScale / 1e9
        if let ticks, ticks.isFinite, ticks > 0 { duration = ticks * seconds }

        if let cuesOffset, let element = EBMLElement(data, at: cuesOffset, end: segment.end), element.id == 0x1C53_BB6B {
            for point in Children(data, element) where point.id == 0xBB {
                var time: Double?
                var position: UInt64?
                for field in Children(data, point) {
                    if field.id == 0xB3 { time = Double(field.uint(data)) * seconds }
                    if field.id == 0xB7, position == nil {
                        position = Children(data, field).first { $0.id == 0xF1 }?.uint(data)
                    }
                }
                if let time, let position, position < UInt64(data.count) {
                    cues.append(Cue(time: time, offset: segment.start + Int(position)))
                }
            }
            cues.sort { $0.time < $1.time }
        }
    }

    /// Packets of one track, starting at the last indexed position at or before `time`.
    func packets(of track: Track, from time: Double = 0) -> PacketReader {
        let offset = cues.last { $0.time <= time }?.offset ?? firstCluster ?? data.count
        return PacketReader(data: data, offset: offset, scale: timestampScale / 1e9, track: track)
    }

    struct PacketReader: Sequence, IteratorProtocol {
        fileprivate let data: Data
        fileprivate var offset: Int
        fileprivate let scale: Double
        fileprivate let track: Track
        private var clusterTime = 0.0

        fileprivate init(data: Data, offset: Int, scale: Double, track: Track) {
            (self.data, self.offset, self.scale, self.track) = (data, offset, scale, track)
        }

        mutating func next() -> Packet? {
            while let element = EBMLElement(data, at: offset, end: data.count) {
                switch element.id {
                case 0x1F43_B675: // Cluster: step inside, which also covers clusters of unknown size
                    offset = element.start
                case 0xA0: // BlockGroup
                    offset = element.end
                    let fields = Array(Children(data, element))
                    if let block = fields.first(where: { $0.id == 0xA1 }),
                       let packet = readPacket(block, keyframe: !fields.contains { $0.id == 0xFB }) { return packet }
                case 0xE7:
                    clusterTime = Double(element.uint(data))
                    offset = element.end
                case 0xA3:
                    offset = element.end
                    if let packet = readPacket(element, keyframe: nil) { return packet }
                default:
                    offset = element.end
                }
            }
            return nil
        }

        private func readPacket(_ block: EBMLElement, keyframe: Bool?) -> Packet? {
            guard let number = VInt(data, at: block.start, end: block.end), number.value == track.number else { return nil }
            let head = block.start + number.length
            guard head + 3 <= block.end else { return nil }
            let relative = Int16(bitPattern: UInt16(data[head]) << 8 | UInt16(data[head + 1]))
            let flags = data[head + 2]
            guard let ranges = Self.frames(data, head + 3, block.end, lacing: flags >> 1 & 3) else { return nil }
            return Packet(time: (clusterTime + Double(relative)) * scale,
                          isKeyframe: keyframe ?? (flags & 0x80 != 0),
                          frames: ranges.map { track.strippedHeader + data[$0] })
        }

        /// Several small frames can share one block ("lacing"); returns the byte range of each.
        private static func frames(_ data: Data, _ start: Int, _ end: Int, lacing: UInt8) -> [Range<Int>]? {
            guard lacing != 0 else { return [start..<end] }
            guard start < end else { return nil }
            let count = Int(data[start]) + 1
            var offset = start + 1
            var sizes: [Int] = []
            switch lacing {
            case 1: // Xiph
                for _ in 1..<count {
                    var size = 0
                    while true {
                        guard offset < end else { return nil }
                        let byte = Int(data[offset])
                        offset += 1
                        size += byte
                        if byte != 255 { break }
                    }
                    sizes.append(size)
                }
            case 3: // EBML
                for index in 1..<count {
                    guard let value = VInt(data, at: offset, end: end), value.value < 1 << 40 else { return nil }
                    offset += value.length
                    let bias = (1 << (7 * value.length - 1)) - 1
                    let size = index == 1 ? Int(value.value) : sizes[index - 2] + Int(value.value) - bias
                    guard size >= 0 else { return nil }
                    sizes.append(size)
                }
            default: // Fixed
                guard (end - offset) % count == 0 else { return nil }
                sizes = Array(repeating: (end - offset) / count, count: count - 1)
            }
            var ranges: [Range<Int>] = []
            for size in sizes {
                guard size <= end - offset else { return nil }
                ranges.append(offset..<offset + size)
                offset += size
            }
            return ranges + [offset..<end]
        }
    }

    // MARK: Track header

    private static func track(_ data: Data, _ entry: EBMLElement) -> Track {
        var track = Track()
        for field in Children(data, entry) {
            switch field.id {
            case 0xD7: track.number = field.uint(data)
            case 0x83: track.kind = Track.Kind(rawValue: field.uint(data))
            case 0x86: track.codec = field.string(data)
            case 0x63A2: track.codecPrivate = field.bytes(data)
            case 0x536E: track.name = field.string(data)
            case 0x22B59C: track.language = track.language ?? field.string(data)
            case 0x22B59D: track.language = field.string(data)
            case 0x23E383: track.frameDuration = field.uint(data)
            case 0xE0:
                for video in Children(data, field) {
                    switch video.id {
                    case 0xB0: track.width = video.int(data)
                    case 0xBA: track.height = video.int(data)
                    case 0x54B0: track.displayWidth = video.int(data)
                    case 0x54BA: track.displayHeight = video.int(data)
                    case 0x55B0:
                        for color in Children(data, video) {
                            switch color.id {
                            case 0x55B1: track.matrix = color.int(data)
                            case 0x55B2: track.bitDepth = color.int(data)
                            case 0x55B9: track.fullRange = color.uint(data) == 2
                            case 0x55BA: track.transfer = color.int(data)
                            case 0x55BB: track.primaries = color.int(data)
                            default: break
                            }
                        }
                    default: break
                    }
                }
            case 0xE1:
                for audio in Children(data, field) {
                    switch audio.id {
                    case 0xB5: track.sampleRate = audio.float(data)
                    case 0x9F: track.channels = audio.int(data)
                    case 0x6264: track.bitDepth = audio.int(data)
                    default: break
                    }
                }
            case 0x6D80:
                for encoding in Children(data, field) {
                    let fields = Array(Children(data, encoding))
                    guard let compression = fields.first(where: { $0.id == 0x5034 }) else {
                        track.isEncoded = true
                        continue
                    }
                    let settings = Array(Children(data, compression))
                    if settings.first(where: { $0.id == 0x4254 })?.uint(data) == 3 {
                        track.strippedHeader = settings.first { $0.id == 0x4255 }?.bytes(data) ?? Data()
                    } else {
                        track.isEncoded = true
                    }
                }
            default: break
            }
        }
        return track
    }
}

// MARK: - EBML

private struct VInt {
    let value: UInt64
    let length: Int
    let isUnknown: Bool

    init?(_ data: Data, at offset: Int, end: Int, keepMarker: Bool = false) {
        guard offset >= 0, offset < end else { return nil }
        let first = data[offset]
        length = first.leadingZeroBitCount + 1
        guard length <= 8, offset + length <= end else { return nil }
        var value = UInt64(first)
        if !keepMarker { value &= (1 << (8 - length)) - 1 }
        for index in 1..<max(length, 1) { value = value << 8 | UInt64(data[offset + index]) }
        self.value = value
        isUnknown = value == (1 << (7 * length)) - 1
    }
}

private struct EBMLElement {
    let id: UInt64
    let header: Int
    let start: Int
    let end: Int

    init?(_ data: Data, at offset: Int, end limit: Int) {
        guard let id = VInt(data, at: offset, end: limit, keepMarker: true), id.length <= 4,
              let size = VInt(data, at: offset + id.length, end: limit) else { return nil }
        self.id = id.value
        header = offset
        start = offset + id.length + size.length
        // A truncated download still plays up to where it ends.
        end = size.isUnknown || size.value > UInt64(limit - start) ? limit : start + Int(size.value)
    }

    func bytes(_ data: Data) -> Data { Data(data[start..<end]) }
    func string(_ data: Data) -> String { String(decoding: data[start..<end].prefix { $0 != 0 }, as: UTF8.self) }
    func uint(_ data: Data) -> UInt64 { data[start..<end].prefix(8).reduce(0) { $0 << 8 | UInt64($1) } }
    func int(_ data: Data) -> Int { Int(clamping: uint(data)) }
    func float(_ data: Data) -> Double {
        end - start == 4 ? Double(Float(bitPattern: UInt32(uint(data)))) : Double(bitPattern: uint(data))
    }
}

private struct Children: Sequence, IteratorProtocol {
    let data: Data
    var offset: Int
    let end: Int

    init(_ data: Data, _ parent: EBMLElement) {
        (self.data, offset, end) = (data, parent.start, parent.end)
    }

    mutating func next() -> EBMLElement? {
        guard let element = EBMLElement(data, at: offset, end: end) else { return nil }
        offset = element.end
        return element
    }
}
