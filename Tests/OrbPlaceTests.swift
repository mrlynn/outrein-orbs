import CoreGraphics
import XCTest
@testable import OrbsLogic

final class OrbPlaceTests: XCTestCase {
    private let ball: CGFloat = 64
    private let laptop = OrbPlace.Screen(id: "1", visible: CGRect(x: 0, y: 0, width: 1440, height: 900))
    private let external = OrbPlace.Screen(id: "2", visible: CGRect(x: 1440, y: 0, width: 1920, height: 1080))

    func testFirstLaunchFallsBackToTheCorner() {
        let restored = OrbPlace.restore(saved: nil, screens: [laptop], ball: ball)
        XCTAssertEqual(restored?.isCorner, true)
        XCTAssertEqual(restored?.frame, OrbPlace.cornerFrame(on: laptop, ball: ball))
    }

    func testMovedOrbComesBackToTheSamePlace() {
        let placed = CGRect(x: 400, y: 220, width: ball, height: ball)
        let saved = OrbPlace.save(ball: placed, screens: [laptop], isCorner: false)
        let restored = OrbPlace.restore(saved: saved, screens: [laptop], ball: ball)
        XCTAssertEqual(restored?.isCorner, false)
        XCTAssertEqual(restored?.frame.origin.x ?? -1, placed.origin.x, accuracy: 0.5)
        XCTAssertEqual(restored?.frame.origin.y ?? -1, placed.origin.y, accuracy: 0.5)
    }

    func testBackToCornerIsRemembered() {
        let saved = OrbPlace.save(ball: OrbPlace.cornerFrame(on: laptop, ball: ball),
                                  screens: [laptop], isCorner: true)
        XCTAssertEqual(saved?.isCorner, true)
        let restored = OrbPlace.restore(saved: saved, screens: [laptop], ball: ball)
        XCTAssertEqual(restored?.isCorner, true)
        XCTAssertEqual(restored?.frame, OrbPlace.cornerFrame(on: laptop, ball: ball))
    }

    func testMissingScreenFallsBackToTheCorner() {
        let placed = CGRect(x: 1600, y: 200, width: ball, height: ball)
        let saved = OrbPlace.save(ball: placed, screens: [laptop, external], isCorner: false)
        XCTAssertEqual(saved?.screenID, "2")
        let restored = OrbPlace.restore(saved: saved, screens: [laptop], ball: ball)
        XCTAssertEqual(restored?.isCorner, true)
        XCTAssertEqual(restored?.frame, OrbPlace.cornerFrame(on: laptop, ball: ball))
    }

    func testSmallerDisplayKeepsTheOrbOnScreen() {
        let placed = CGRect(x: 1800, y: 900, width: ball, height: ball)
        let saved = OrbPlace.save(ball: placed, screens: [external], isCorner: false)
        let smaller = OrbPlace.Screen(id: "2", visible: CGRect(x: 0, y: 0, width: 800, height: 600))
        let restored = OrbPlace.restore(saved: saved, screens: [smaller], ball: ball)
        guard let frame = restored?.frame else { return XCTFail("expected a restored frame") }
        let inside = smaller.visible.insetBy(dx: OrbPlace.edgeInset, dy: OrbPlace.edgeInset)
        XCTAssertTrue(inside.contains(frame), "orb \(frame) should stay inside \(inside)")
    }

    func testCornerOffsetSurvivesATallerScreen() {
        let placed = CGRect(x: 1300, y: 40, width: ball, height: ball)
        let saved = OrbPlace.save(ball: placed, screens: [laptop], isCorner: false)
        XCTAssertEqual(saved?.corner, .bottomRight)
        let taller = OrbPlace.Screen(id: "1", visible: CGRect(x: 0, y: 0, width: 1440, height: 1100))
        let restored = OrbPlace.restore(saved: saved, screens: [taller], ball: ball)
        XCTAssertEqual(restored?.frame.maxX ?? -1, placed.maxX, accuracy: 0.5)
        XCTAssertEqual(restored?.frame.minY ?? -1, placed.minY, accuracy: 0.5)
    }
}
