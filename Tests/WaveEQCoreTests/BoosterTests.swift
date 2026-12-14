import XCTest
import WaveEQCore
import WaveEQRealtime

final class BoosterTests: XCTestCase {
    private func render(_ dsp: OpaquePointer, amplitude: Float) -> [Float] {
        var input = [Float](repeating: amplitude,count: 4800*2)
        var output = [Float](repeating: 0,count: input.count)
        let status = input.withUnsafeMutableBufferPointer { a in
            output.withUnsafeMutableBufferPointer { b in
                WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,4800)
            }
        }
        XCTAssertEqual(status,0)
        return output
    }

    func testAmplificationAndCeiling() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,1,0.8)
        WaveEQDSPSetBoosterDB(dsp,6)
        let quiet = render(dsp,amplitude: 0.2)
        XCTAssertLessThan(quiet[0],0.21)
        XCTAssertEqual(quiet.last!,0.2*pow(10,6.0/20),accuracy: 0.001)
        WaveEQDSPSetBoosterDB(dsp,12)
        let loud = render(dsp,amplitude: 0.6)
        XCTAssertTrue(loud.allSatisfy { abs($0)<=0.800001 })
        XCTAssertGreaterThan(WaveEQDSPGainReductionDB(dsp),0)
        WaveEQDSPSetBoosterDB(dsp,0)
        WaveEQDSPSetLimiter(dsp,0,0.8)
        XCTAssertEqual(render(dsp,amplitude: 0.2).last!,0.2,accuracy: 0.0001)
    }

    func testBypassPreventsAmplification() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetBoosterDB(dsp,12)
        WaveEQDSPSetLimiter(dsp,0,0.8)
        XCTAssertEqual(render(dsp,amplitude: 0.2).last!,0.2,accuracy: 0.0001)
    }

    func testPolicy() {
        XCTAssertEqual(BoosterPolicy.effectiveDB(20,limiterEnabled: true,routeCount: 1,sharedOnly: true),12)
        XCTAssertEqual(BoosterPolicy.effectiveDB(6,limiterEnabled: false,routeCount: 1,sharedOnly: true),0)
        XCTAssertEqual(BoosterPolicy.effectiveDB(6,limiterEnabled: true,routeCount: 2,sharedOnly: false),0)
        XCTAssertEqual(BoosterPolicy.effectiveDB(.nan,limiterEnabled: true,routeCount: 1,sharedOnly: true),0)
    }
}
