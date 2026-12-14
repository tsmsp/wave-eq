import XCTest
import WaveEQCore
import WaveEQRealtime

final class StereoEnhancementTests: XCTestCase {
    private func render(_ dsp: OpaquePointer,_ left: Float,_ right: Float) -> [Float] {
        var input = (0..<4800).flatMap { _ in [left,right] }
        var output = [Float](repeating: 0,count: input.count)
        let status = input.withUnsafeMutableBufferPointer { a in
            output.withUnsafeMutableBufferPointer { b in
                WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,4800)
            }
        }
        XCTAssertEqual(status,0)
        return Array(output.suffix(2))
    }
    func testNeutralAndMono() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        XCTAssertEqual(render(dsp,0.4,-0.2),[0.4,-0.2])
        WaveEQDSPSetStereo(dsp,0,0)
        for x in render(dsp,0.4,-0.2) { XCTAssertEqual(x,0.1,accuracy: 0.0001) }
        WaveEQDSPSetStereo(dsp,1,0)
        let restored = render(dsp,0.4,-0.2)
        XCTAssertEqual(restored[0],0.4,accuracy: 0.0001)
        XCTAssertEqual(restored[1],-0.2,accuracy: 0.0001)
    }
    func testWidthHeadroomAndNarrowing() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetStereo(dsp,1.5,0)
        let wide=render(dsp,0.4,0)
        XCTAssertEqual(wide[0],1.0/3,accuracy: 0.0001)
        XCTAssertEqual(wide[1],-1.0/15,accuracy: 0.0001)
        WaveEQDSPSetStereo(dsp,0.5,0)
        let narrow=render(dsp,0.4,0)
        XCTAssertEqual(narrow[0],0.3,accuracy: 0.0001)
        XCTAssertEqual(narrow[1],0.1,accuracy: 0.0001)
    }
    func testCrossfeedAndCenter() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetStereo(dsp,1,0.35)
        let mixed=render(dsp,0.4,0)
        XCTAssertEqual(mixed[0],0.33,accuracy: 0.0001)
        XCTAssertEqual(mixed[1],0.07,accuracy: 0.0001)
        let centered=render(dsp,0.3,0.3)
        XCTAssertEqual(centered[0],0.3,accuracy: 0.0001)
        XCTAssertEqual(centered[1],0.3,accuracy: 0.0001)
    }
    func testBalanceAndLimiterOrder() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetStereo(dsp,0,0)
        WaveEQDSPSetBalance(dsp,1)
        WaveEQDSPSetLimiter(dsp,1,0.5)
        let out=render(dsp,0.9,0.9)
        XCTAssertEqual(out[0],0,accuracy: 0.0001)
        XCTAssertEqual(out[1],0.5,accuracy: 0.0001)
        XCTAssertGreaterThan(WaveEQDSPGainReductionDB(dsp),0)
    }
    func testPersistenceAndEffectiveValues() throws {
        var settings=StereoSettings(width: 9,crossfeed: -1)
        XCTAssertEqual(settings.width,1.5)
        XCTAssertEqual(settings.crossfeed,0)
        XCTAssertEqual(settings.effectiveWidth,1)
        settings.enabled=true
        settings.setCrossfeed(0.2)
        XCTAssertEqual(settings.effectiveWidth,1.5)
        XCTAssertEqual(settings.effectiveCrossfeed,0.2)
        settings.mono=true
        XCTAssertEqual(settings.effectiveWidth,0)
        XCTAssertEqual(settings.effectiveCrossfeed,0)
        let restored=try JSONDecoder().decode(StereoSettings.self,from: JSONEncoder().encode(settings))
        XCTAssertEqual(restored,settings)
    }
}
