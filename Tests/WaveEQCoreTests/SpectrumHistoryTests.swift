import XCTest
@testable import WaveEQCore

final class SpectrumHistoryTests: XCTestCase {
    func testActualBandCountAndNormalization() {
        var h = SpectrumHistory()
        h.sample([1,0.001,.nan],at: 1)
        XCTAssertEqual(h.levels.count,AudioMeter.bandCount)
        XCTAssertEqual(h.levels[0],1)
        XCTAssertEqual(h.levels[1],0)
        XCTAssertEqual(h.levels[2],0)
        XCTAssertEqual(h.levels[15],0)
    }
    func testPeakHoldAndDecay() {
        var h = SpectrumHistory()
        h.sample([1],at: 1)
        h.sample([0],at: 1.5)
        XCTAssertEqual(h.peaks[0],1)
        h.sample([0],at: 2.25)
        XCTAssertEqual(h.peaks[0],0.8,accuracy: 0.00001)
        h.sample([0],at: 5)
        XCTAssertEqual(h.peaks[0],0)
    }
    func testHistoryBoundedAndExpires() {
        var h = SpectrumHistory()
        for i in 0..<1000 { h.sample([0.2],at: Double(i)*0.1) }
        XCTAssertLessThanOrEqual(h.frames.count,60)
        XCTAssertTrue(h.frames.allSatisfy { 99.9-$0.time < 6 })
        h.sample([0],at: 110)
        XCTAssertEqual(h.frames.count,1)
    }
    func testDuplicateTimeAndReset() {
        var h = SpectrumHistory()
        h.sample([1],at: 1)
        h.sample([0],at: 1)
        XCTAssertEqual(h.frames.count,1)
        h.reset()
        XCTAssertTrue(h.frames.isEmpty)
        XCTAssertTrue(h.peaks.allSatisfy { $0 == 0 })
    }
    func testClockDiscontinuity() {
        var h = SpectrumHistory()
        h.sample([1],at: 10)
        h.sample([0],at: 1)
        XCTAssertEqual(h.frames.count,1)
        XCTAssertEqual(h.peaks[0],0)
    }
}
