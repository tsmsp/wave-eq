import XCTest
import WaveEQCore
import WaveEQRealtime

final class CompressorTests: XCTestCase {
    private func render(_ dsp: OpaquePointer,left: Float,right: Float,frames: Int = 48000)->[Float] {
        var input=(0..<frames).flatMap { _ in [left,right] }
        var output=[Float](repeating: 0,count: input.count)
        let status=input.withUnsafeMutableBufferPointer { a in
            output.withUnsafeMutableBufferPointer { b in
                WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,UInt32(frames))
            }
        }
        XCTAssertEqual(status,0)
        return output
    }
    func testCurveAndSettings() throws {
        var s=CompressorSettings(enabled: true,threshold: -20,ratio: 4)
        XCTAssertEqual(s.outputDB(-30),-30)
        XCTAssertEqual(s.outputDB(0),-15)
        s.setMakeup(100);s.setAttack(.nan);s.setRelease(1)
        XCTAssertEqual(s.makeup,6);XCTAssertEqual(s.attack,10);XCTAssertEqual(s.release,20)
        XCTAssertEqual(s.effectiveMakeup(allowed: false),0)
        XCTAssertEqual(try JSONDecoder().decode(CompressorSettings.self,from: JSONEncoder().encode(s)),s)
    }
    func testLinkedCompressionAndBypass() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        WaveEQDSPSetCompressor(dsp,1,-20,4,1,20,0)
        let out=render(dsp,left: 0.8,right: 0.2)
        let expected=Float(0.8*pow(8.0,-0.75))
        XCTAssertEqual(out[out.count-2],expected,accuracy: 0.001)
        XCTAssertEqual(out.last!,expected/4,accuracy: 0.001)
        XCTAssertGreaterThan(WaveEQDSPCompressorReductionDB(dsp),12)
        WaveEQDSPSetCompressor(dsp,0,-20,4,1,20,0)
        XCTAssertEqual(render(dsp,left: 0.8,right: 0.2).last!,0.2,accuracy: 0.0001)
        XCTAssertEqual(WaveEQDSPCompressorReductionDB(dsp),0)
    }
    func testAttackReleaseAndQuiet() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetCompressor(dsp,1,-20,4,10,150,0)
        XCTAssertEqual(render(dsp,left: 0.05,right: 0.05).last!,0.05,accuracy: 0.0001)
        let loud=render(dsp,left: 0.8,right: 0.8)
        XCTAssertGreaterThan(loud[0],loud.last!)
        let quiet=render(dsp,left: 0.05,right: 0.05,frames: 96000)
        XCTAssertLessThan(quiet[0],0.04)
        XCTAssertEqual(quiet.last!,0.05,accuracy: 0.0001)
    }
    func testMakeupAndLimiter() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,1,0.5)
        WaveEQDSPSetCompressor(dsp,1,-20,1,1,20,6)
        XCTAssertEqual(render(dsp,left: 0.1,right: 0.1).last!,0.199526,accuracy: 0.001)
        XCTAssertTrue(render(dsp,left: 0.8,right: 0.8).allSatisfy { abs($0)<=0.500001 })
        WaveEQDSPSetLimiter(dsp,0,0.5)
        XCTAssertEqual(render(dsp,left: 0.1,right: 0.1).last!,0.1,accuracy: 0.0001)
    }
    func testMeterEnvelope() {
        let m=AudioMeter.envelope([AudioMeter(gainReductionDB: 2,compressorReductionDB: 8),AudioMeter(gainReductionDB: 4,compressorReductionDB: 3)])
        XCTAssertEqual(m.gainReductionDB,4)
        XCTAssertEqual(m.compressorReductionDB,8)
    }
}
