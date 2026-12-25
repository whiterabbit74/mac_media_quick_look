import AVFoundation
import XCTest

final class MatroskaTests: XCTestCase {
    private func element(_ id: [UInt8], _ body: [UInt8]) -> [UInt8] {
        id + [0x40 | UInt8(body.count >> 8), UInt8(body.count & 0xFF)] + body
    }

    private func sample(block: [UInt8]) -> Data {
        let track = element([0xAE], element([0xD7], [1]) + element([0x83], [2]) + element([0x86], Array("A_AC3".utf8)))
        let cluster = element([0x1F, 0x43, 0xB6, 0x75], element([0xE7], [0x03, 0xE8]) + element([0xA3], block))
        return Data(element([0x1A, 0x45, 0xDF, 0xA3], [])
            + element([0x18, 0x53, 0x80, 0x67], element([0x16, 0x54, 0xAE, 0x6B], track) + cluster))
    }

    func testReadsTracksAndTimestamps() throws {
        let file = try Matroska(data: sample(block: [0x81, 0x00, 0x0A, 0x80, 1, 2, 3]))
        XCTAssertEqual(file.tracks.map(\.codec), ["A_AC3"])
        let packets = Array(file.packets(of: file.tracks[0]))
        XCTAssertEqual(packets.count, 1)
        XCTAssertEqual(packets[0].time, 1.01, accuracy: 0.0001)
        XCTAssertTrue(packets[0].isKeyframe)
        XCTAssertEqual(packets[0].frames, [Data([1, 2, 3])])
    }

    func testSplitsLacedBlocks() throws {
        let xiph: [UInt8] = [0x81, 0, 0, 0x02, 2, 1, 2, 0xA, 0xB, 0xB, 0xC, 0xC, 0xC]
        let ebml: [UInt8] = [0x81, 0, 0, 0x06, 2, 0x81, 0xC0, 0xA, 0xB, 0xB, 0xC, 0xC, 0xC]
        for block in [xiph, ebml] {
            let file = try Matroska(data: sample(block: block))
            XCTAssertEqual(Array(file.packets(of: file.tracks[0])).first?.frames.map(\.count), [1, 2, 3])
        }
    }

    /// Previews open whatever is on disk, so damaged input must never crash or hang.
    func testSurvivesDamagedFiles() throws {
        let original = sample(block: [0x81, 0, 0, 0x06, 2, 0x81, 0xC0, 0xA, 0xB, 0xB, 0xC, 0xC, 0xC])
        var random = SystemRandomNumberGenerator()
        for _ in 0..<20_000 {
            var data = original
            for _ in 0..<3 { data[Int.random(in: 0..<data.count, using: &random)] = UInt8.random(in: 0...255, using: &random) }
            data = Data(data.prefix(Int.random(in: 0...data.count, using: &random)))
            guard let file = try? Matroska(data: data) else { continue }
            for track in file.tracks {
                _ = file.format(of: track)
                for _ in file.packets(of: track) {}
            }
        }
    }
}
