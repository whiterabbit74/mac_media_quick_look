import XCTest

final class MediaInfoTests: XCTestCase {
    func testFormatting() {
        XCTAssertEqual(MediaInfo.frameRate(24000.0 / 1001), "23.976 fps")
        XCTAssertEqual(MediaInfo.frameRate(30), "30 fps")
        XCTAssertEqual(MediaInfo.bitrate(5_240_000), "5.2 Mbps")
        XCTAssertEqual(MediaInfo.bitrate(128_000), "128 kbps")
        XCTAssertEqual(MediaInfo.time(59.6), "1:00")
        XCTAssertEqual(MediaInfo.time(3_725), "1:02:05")
        XCTAssertEqual(MediaInfo.videoCodecName(0x6176_6331), "H.264")
        XCTAssertEqual(MediaInfo.audioCodecName(0x6161_6320), "AAC")
    }

    func testUnreadableFileStillReportsSize() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mp4")
        try Data(repeating: 0, count: 2_000).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let info = await MediaInfo.load(url)

        guard case .unplayable = info.source else { return XCTFail("expected unplayable") }
        XCTAssertTrue(info.sections.last!.rows.contains { $0.label == "Size" })
    }
}
