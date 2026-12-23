import XCTest
@testable import KidsWorkoutCoach

@MainActor
final class CoachCoreTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "tests")
        defaults.removePersistentDomain(forName: "tests")
    }

    func testStartScreenHasThemesAndEverySlotHasADemo() throws {
        let core = CoachCore(defaults: defaults)
        XCTAssertNil(core.loadError)
        let s = try XCTUnwrap(core.snapshot)
        XCTAssertEqual(s.status, "idle")
        XCTAssertEqual(s.themes.count, 6)
        for slot in s.slots {
            for skin in Skin.allCases {
                XCTAssertNotNil(DemoView.url(for: slot.moveID, skin: skin), "\(skin) \(slot.id)")
            }
        }
    }

    func testAFullWorkoutEarnsAStarAndSkippingThroughDoesNot() throws {
        let core = CoachCore(defaults: defaults)
        finish(core, with: "skip")
        XCTAssertFalse(try XCTUnwrap(core.snapshot).week.contains { $0.done })
        core.act("finishDone")
        finish(core, with: "done")
        XCTAssertTrue(try XCTUnwrap(core.snapshot).week.contains { $0.today && $0.done })
    }

    func testAWorkoutSurvivesARelaunch() throws {
        let core = CoachCore(defaults: defaults)
        core.act("start")
        core.act("done")
        let again = try XCTUnwrap(CoachCore(defaults: defaults).snapshot)
        XCTAssertFalse(again.isIdle)
        XCTAssertEqual(again.finishedCount, 1)
    }

    private func finish(_ core: CoachCore, with action: String) {
        core.act("start")
        for _ in 0..<60 where core.snapshot?.isFinished == false {
            core.act(core.snapshot?.isResting == true ? "skipRest" : action)
        }
        XCTAssertEqual(core.snapshot?.status, "finished")
    }
}
