import XCTest
import WaveEQCore
import WaveEQRealtime

final class LimiterTests: XCTestCase {
    private func render(_ dsp: OpaquePointer,_ samples: [Float]) -> [Float] {
        var input = samples
        var output = [Float](repeating: 0,count: input.count)
        let frames = UInt32(input.count/2)
        let status = input.withUnsafeMutableBufferPointer { a in
            output.withUnsafeMutableBufferPointer { b in
                WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,frames)
            }
        }
        XCTAssertEqual(status,0)
        return output
    }
    func testStereoPeakCeilingAndLinking() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,1,0.5)
        let output = render(dsp,[2,0.4,-2,-0.4])
        XCTAssertEqual(output[0],0.5,accuracy: 0.00001)
        XCTAssertEqual(output[1],0.1,accuracy: 0.00001)
        XCTAssertEqual(output[2],-0.5,accuracy: 0.00001)
        XCTAssertGreaterThan(WaveEQDSPGainReductionDB(dsp),11.9)
    }
    func testReleaseAndQuietSignal() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,1,0.5)
        XCTAssertEqual(render(dsp,[0.2,-0.2])[0],0.2,accuracy: 0.00001)
        _ = render(dsp,[2,2])
        let tail = render(dsp,[Float](repeating: 0.2,count: 48000*2))
        XCTAssertLessThan(tail[0],0.1)
        XCTAssertEqual(tail.last!,0.2,accuracy: 0.001)
        XCTAssertTrue(tail.allSatisfy { abs($0) <= 0.5 })
    }
    func testBypassAndNoDelay() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(44100))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,0.5)
        XCTAssertEqual(render(dsp,[2,0.3,0.1,-2]),[1,0.3,0.1,-1])
        XCTAssertEqual(WaveEQDSPGainReductionDB(dsp),0)
        WaveEQDSPSetLimiter(dsp,1,0.5)
        XCTAssertEqual(render(dsp,[0.2,0.3]),[0.2,0.3])
    }
    func testSettingsAndMeterPersistence() throws {
        var settings = LimiterSettings(ceilingDB: -30)
        XCTAssertEqual(settings.ceilingDB,-12)
        settings.setCeiling(5)
        XCTAssertEqual(settings.linearCeiling,1)
        settings.setCeiling(.nan)
        XCTAssertEqual(settings.ceilingDB,-1)
        let restored = try JSONDecoder().decode(LimiterSettings.self,from: JSONEncoder().encode(settings))
        XCTAssertEqual(restored,settings)
        XCTAssertEqual(AudioMeter.envelope([AudioMeter(gainReductionDB: 2),AudioMeter(gainReductionDB: 5)]).gainReductionDB,5)
    }
    func testCeilingAcrossBlocksAndSampleRates() throws {
        for rate in [44100.0,48000,96000] {
            let dsp = try XCTUnwrap(WaveEQDSPCreate(rate))
            defer { WaveEQDSPDestroy(dsp) }
            WaveEQDSPSetLimiter(dsp,1,0.8)
            for block in 0..<8 {
                let input = (0..<256).flatMap { i -> [Float] in
                    let t = Double(block*256+i)/rate
                    return [Float(1.7*sin(2*Double.pi*440*t)),Float(1.3*cos(2*Double.pi*1300*t))]
                }
                XCTAssertTrue(render(dsp,input).allSatisfy { $0.isFinite && abs($0) <= 0.800001 })
            }
        }
    }
}
