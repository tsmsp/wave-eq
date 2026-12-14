import XCTest
import WaveEQCore
import WaveEQRealtime

final class EchoDelayTests: XCTestCase {
    private func render(_ dsp: OpaquePointer,_ input: [Float])->[Float] {
        var samples=input
        var output=[Float](repeating: 0,count: samples.count)
        let frames=UInt32(samples.count/2)
        let status=samples.withUnsafeMutableBufferPointer { a in
            output.withUnsafeMutableBufferPointer { b in
                WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,frames)
            }
        }
        XCTAssertEqual(status,0)
        return output
    }
    private func silence(_ dsp: OpaquePointer,_ frames: Int)->[Float] {
        render(dsp,[Float](repeating: 0,count: frames*2))
    }
    private func impulse(_ dsp: OpaquePointer,_ frames: Int)->[Float] {
        var x=[Float](repeating: 0,count: frames*2);x[0]=0.5;x[1]=0.5
        return render(dsp,x)
    }
    func testPresetsAndPersistence() throws {
        XCTAssertEqual(EchoPreset.allCases.count,6)
        var s=EchoDelaySettings(enabled: true,preset: .pingPong)
        s.parameters.setFeedback(100);s.parameters.setTime(.nan)
        XCTAssertEqual(s.parameters.feedback,80);XCTAssertEqual(s.parameters.time,100)
        XCTAssertTrue(s.customized)
        XCTAssertEqual(try JSONDecoder().decode(EchoDelaySettings.self,from: JSONEncoder().encode(s)),s)
        s.reset();XCTAssertFalse(s.customized)
        s.select(.tape);XCTAssertEqual(s.parameters,EchoPreset.tape.parameters)
    }
    func testDelayTimingAndFeedback() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        WaveEQDSPSetEcho(dsp,1,100,50,50,0,0)
        _=silence(dsp,2400)
        let out=impulse(dsp,20000)
        XCTAssertEqual(out[0],0.25,accuracy: 0.0001)
        XCTAssertTrue(out[2..<9600].allSatisfy { $0==0 })
        XCTAssertEqual(out[9600],0.125,accuracy: 0.0001)
        XCTAssertEqual(out[19200],0.0625,accuracy: 0.0001)
        XCTAssertEqual(out[28800],0.03125,accuracy: 0.0001)
    }
    func testPingPong() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        WaveEQDSPSetEcho(dsp,1,100,50,100,0,1)
        _=silence(dsp,2400)
        let out=impulse(dsp,16000)
        XCTAssertEqual(out[9600],0.25,accuracy: 0.0001)
        XCTAssertEqual(out[9601],0,accuracy: 0.0001)
        XCTAssertEqual(out[19200],0,accuracy: 0.0001)
        XCTAssertEqual(out[19201],0.125,accuracy: 0.0001)
    }
    func testBypassMuteAndNoStaleTail() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetEcho(dsp,1,100,80,100,0,0)
        _=silence(dsp,2400);_=impulse(dsp,6000)
        WaveEQDSPSetEcho(dsp,0,100,80,100,0,0)
        XCTAssertTrue(silence(dsp,4800).suffix(2000).allSatisfy { $0==0 })
        WaveEQDSPSetEcho(dsp,1,100,80,100,0,0)
        XCTAssertTrue(silence(dsp,16000).allSatisfy { $0==0 })
        _=impulse(dsp,6000)
        let flat=[Float](repeating: 0,count: 10)
        flat.withUnsafeBufferPointer { WaveEQDSPConfigure(dsp,$0.baseAddress!,0) }
        XCTAssertTrue(silence(dsp,4800).suffix(2000).allSatisfy { $0==0 })
        flat.withUnsafeBufferPointer { WaveEQDSPConfigure(dsp,$0.baseAddress!,1) }
        XCTAssertTrue(silence(dsp,16000).allSatisfy { $0==0 })
    }
    func testLimiterAndChangingDelay() throws {
        for rate in [8000.0,48000,96000,384000] {
            let dsp=try XCTUnwrap(WaveEQDSPCreate(rate));defer { WaveEQDSPDestroy(dsp) }
            WaveEQDSPSetLimiter(dsp,1,0.5)
            WaveEQDSPSetSpectrumEnabled(dsp,0)
            for ms: Float in [20,1000,250] {
                WaveEQDSPSetEcho(dsp,1,ms,80,70,30,1)
                let out=render(dsp,[Float](repeating: 0.9,count: Int(rate)*2))
                XCTAssertTrue(out.allSatisfy { $0.isFinite && abs($0)<=0.500001 })
            }
        }
    }
}
