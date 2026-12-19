import SwiftUI
import XCTest
@testable import NotchStudio

final class MotionTests: XCTestCase {
    /// Plain UI springs must not bounce; interactive ones bounce a little (0.1 – 0.3).
    func testSpringPresetsFollowTheBounceRule() {
        for spring in [Motion.standard, Motion.content, Motion.hudDismiss, Motion.collapse, Motion.hoverRelease] {
            XCTAssertEqual(spring.bounce, 0, accuracy: 0.0001)
        }
        for spring in [Motion.hudAppear, Motion.hoverSwell, Motion.expand, Motion.press] {
            XCTAssertGreaterThanOrEqual(spring.bounce, 0.1 - 0.0001)
            XCTAssertLessThanOrEqual(spring.bounce, 0.3 + 0.0001)
        }
    }

    /// The hand-off used by SpringDriver: a spring started with the finger's velocity
    /// leaves at exactly that velocity, then settles on the target.
    func testSpringKeepsInitialVelocityAndSettles() {
        let spring = Motion.expand
        let delta = 0.6
        let fingerVelocity = 3.0

        let startVelocity = spring.velocity(target: delta, initialVelocity: fingerVelocity, time: 0)
        XCTAssertEqual(startVelocity, fingerVelocity, accuracy: 0.01)

        let startValue = spring.value(target: delta, initialVelocity: fingerVelocity, time: 0)
        XCTAssertEqual(startValue, 0, accuracy: 0.0001)

        let settle = spring.settlingDuration(target: delta, initialVelocity: fingerVelocity, epsilon: 0.0005)
        let endValue = spring.value(target: delta, initialVelocity: fingerVelocity, time: settle + 0.05)
        XCTAssertEqual(endValue, delta, accuracy: 0.002)
    }

    func testRubberBandFollowsInsideAndResistsOutside() {
        XCTAssertEqual(NotchViewModel.rubberBand(0.4), 0.4, accuracy: 0.0001)
        XCTAssertEqual(NotchViewModel.rubberBand(1), 1, accuracy: 0.0001)

        let pastOpen = NotchViewModel.rubberBand(2)
        XCTAssertGreaterThan(pastOpen, 1)
        XCTAssertLessThan(pastOpen, 1.12)

        let pastClosed = NotchViewModel.rubberBand(-1)
        XCTAssertLessThan(pastClosed, 0)
        XCTAssertGreaterThan(pastClosed, -0.06)
    }

    func testScrollTrackerEstimatesVelocity() {
        var tracker = ScrollTracker()
        tracker.begin(at: 0, time: 10.0)
        tracker.move(by: 0.1, time: 10.02)
        tracker.move(by: 0.1, time: 10.04)
        XCTAssertTrue(tracker.isActive)
        XCTAssertEqual(tracker.rawValue, 0.2, accuracy: 0.0001)
        // 0.2 of the way open in 40 ms = 5 per second.
        XCTAssertEqual(tracker.velocity, 5, accuracy: 0.01)

        tracker.reset()
        XCTAssertFalse(tracker.isActive)
        XCTAssertEqual(tracker.velocity, 0)
    }
}
