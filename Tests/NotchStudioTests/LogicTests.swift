import XCTest
@testable import NotchStudio

final class LogicTests: XCTestCase {
    func testStepsMoveOnASixteenStepGrid() {
        let step: Float = 1.0 / 16.0
        XCTAssertEqual(NotchCoordinator.stepped(0.5, by: step, up: true), 0.5625, accuracy: 0.0001)
        XCTAssertEqual(NotchCoordinator.stepped(0.5, by: step, up: false), 0.4375, accuracy: 0.0001)
        // Off-grid values snap to the grid first, like macOS.
        XCTAssertEqual(NotchCoordinator.stepped(0.51, by: step, up: true), 0.5625, accuracy: 0.0001)
        // Never leaves 0...1.
        XCTAssertEqual(NotchCoordinator.stepped(1, by: step, up: true), 1)
        XCTAssertEqual(NotchCoordinator.stepped(0, by: step, up: false), 0)
    }

    func testHUDSymbolsAndPercent() {
        XCTAssertEqual(HUDState(kind: .volume(muted: true), level: 0.8).symbolName, "speaker.slash.fill")
        XCTAssertEqual(HUDState(kind: .volume(muted: true), level: 0.8).percent, 0)
        XCTAssertEqual(HUDState(kind: .volume(muted: false), level: 0.2).symbolName, "speaker.wave.1.fill")
        XCTAssertEqual(HUDState(kind: .volume(muted: false), level: 0.5).symbolName, "speaker.wave.2.fill")
        XCTAssertEqual(HUDState(kind: .volume(muted: false), level: 0.9).symbolName, "speaker.wave.3.fill")
        XCTAssertEqual(HUDState(kind: .brightness, level: 0.3).symbolName, "sun.min.fill")
        XCTAssertEqual(HUDState(kind: .brightness, level: 0.625).percent, 63)
    }

    func testElapsedTimeIsExtrapolatedWhilePlaying() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var info = NowPlayingInfo(
            title: "Song", artist: "Artist", album: "Album",
            artwork: nil, accentColor: nil,
            duration: 200, elapsed: 30, elapsedUpdatedAt: start,
            isPlaying: true, sourceName: "Music", bundleIdentifier: nil
        )
        XCTAssertEqual(info.elapsed(at: start.addingTimeInterval(10)) ?? -1, 40, accuracy: 0.001)
        // Clamped to the track length.
        XCTAssertEqual(info.elapsed(at: start.addingTimeInterval(1_000)) ?? -1, 200, accuracy: 0.001)

        info.isPlaying = false
        XCTAssertEqual(info.elapsed(at: start.addingTimeInterval(10)) ?? -1, 30, accuracy: 0.001)
    }

    func testPlaybackTimeFormatting() {
        XCTAssertEqual(TimeInterval(0).playbackTimeString, "0:00")
        XCTAssertEqual(TimeInterval(187.9).playbackTimeString, "3:07")
        XCTAssertEqual(TimeInterval(3765).playbackTimeString, "1:02:45")
        XCTAssertEqual(TimeInterval.nan.playbackTimeString, "--:--")
    }

    func testNotchShapeStaysInsideItsFrame() {
        let rect = CGRect(x: 0, y: 0, width: 300, height: 40)
        let path = NotchShape(earRadius: 6, bottomRadius: 10).path(in: rect)
        let bounds = path.boundingRect
        XCTAssertEqual(bounds.minX, 0, accuracy: 0.5)
        XCTAssertEqual(bounds.maxX, 300, accuracy: 0.5)
        XCTAssertEqual(bounds.maxY, 40, accuracy: 0.5)
        // The bottom edge is narrower than the top because of the ears.
        XCTAssertFalse(path.contains(CGPoint(x: 2, y: 38)))
        XCTAssertTrue(path.contains(CGPoint(x: 150, y: 20)))
    }
}
