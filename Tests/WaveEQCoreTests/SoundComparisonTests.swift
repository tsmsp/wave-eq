import XCTest
@testable import WaveEQCore

final class SoundComparisonTests: XCTestCase {
    func testEmptyAndSameSlotDoNotSwitch() {
        var c = SoundComparison()
        let s = SoundSnapshot()
        XCTAssertNil(c.switchTo(.a,current: s))
        c.capture(s,in: .a)
        XCTAssertNil(c.switchTo(.a,current: s))
        XCTAssertNil(c.switchTo(.b,current: s))
    }
    func testSwitchPreservesOutgoingEdits() {
        var c = SoundComparison()
        let a = SoundSnapshot()
        var b = a; b.echo.enabled = true
        c.capture(a,in: .a)
        c.capture(b,in: .b)
        var edited = b; edited.space.enabled = true
        XCTAssertEqual(c.switchTo(.a,current: edited),a)
        XCTAssertEqual(c.snapshot(in: .b),edited)
        XCTAssertEqual(c.switchTo(.b,current: a),edited)
    }
    func testInvalidCaptureIgnored() {
        var c = SoundComparison()
        var s = SoundSnapshot(); s.mode = "invalid"
        c.capture(s,in: .a)
        XCTAssertNil(c.active)
        XCTAssertNil(c.a)
    }
}
