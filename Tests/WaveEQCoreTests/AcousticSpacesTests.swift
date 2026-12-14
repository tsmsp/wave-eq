import XCTest
import WaveEQCore
import WaveEQRealtime

final class AcousticSpacesTests: XCTestCase {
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
        var input=[Float](repeating: 0,count: frames*2)
        input[0]=0.5
        return render(dsp,input)
    }
    private func energy(_ x: ArraySlice<Float>)->Double {
        x.reduce(0) { $0+Double($1)*Double($1) }
    }
    func testPresetsAndPersistence() throws {
        XCTAssertEqual(AcousticSpace.allCases.count,10)
        XCTAssertGreaterThan(AcousticSpace.cathedral.parameters.decay,AcousticSpace.smallRoom.parameters.decay)
        var s=AcousticSpaceSettings(enabled: true,preset: .cathedral)
        s.parameters.setDecay(99);s.parameters.setMix(-1);s.parameters.setSize(.nan)
        XCTAssertEqual(s.parameters.decay,10);XCTAssertEqual(s.parameters.mix,0)
        XCTAssertTrue(s.customized)
        XCTAssertEqual(try JSONDecoder().decode(AcousticSpaceSettings.self,from: JSONEncoder().encode(s)),s)
        s.reset();XCTAssertFalse(s.customized)
        s.select(.emptyRoom);XCTAssertEqual(s.parameters,.init(size:35,decay:1.2,mix:30,damping:25,preDelay:12))
    }
    func testDryBypassAndZeroMix() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        let input:[Float]=[0.4,-0.2,0.1,0]
        XCTAssertEqual(render(dsp,input),input)
        WaveEQDSPSetSpace(dsp,1,100,6.5,0,35,45)
        XCTAssertEqual(render(dsp,input),input)
    }
    func testRealTailAndDecay() throws {
        func tail(_ decay: Float)throws->[Float] {
            let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
            WaveEQDSPSetLimiter(dsp,0,1)
            WaveEQDSPSetSpectrumEnabled(dsp,0)
            WaveEQDSPSetSpace(dsp,1,70,decay,100,10,25)
            _=silence(dsp,2400)
            return impulse(dsp,144000)
        }
        let short=try tail(0.4),long=try tail(6.5)
        XCTAssertEqual(energy(long.prefix(2400)),0,accuracy: 0.0000001)
        XCTAssertGreaterThan(energy(long.dropFirst(2400).prefix(48000)),0.000001)
        XCTAssertGreaterThan(energy(long.suffix(96000)),energy(short.suffix(96000))*10+0.000000001)
        XCTAssertTrue(long.allSatisfy { $0.isFinite && abs($0)<=1 })
    }
    func testBypassAndMuteClearTail() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetSpace(dsp,1,100,6.5,100,35,45)
        _=silence(dsp,2400)
        _=impulse(dsp,9600)
        WaveEQDSPSetSpace(dsp,0,100,6.5,100,35,45)
        XCTAssertTrue(silence(dsp,4800).suffix(2000).allSatisfy { $0==0 })
        WaveEQDSPSetSpace(dsp,1,100,6.5,100,35,45)
        XCTAssertTrue(silence(dsp,9600).allSatisfy { $0==0 })
        _=impulse(dsp,9600)
        let flat=[Float](repeating: 0,count: 10)
        flat.withUnsafeBufferPointer { WaveEQDSPConfigure(dsp,$0.baseAddress!,0) }
        XCTAssertTrue(silence(dsp,4800).suffix(2000).allSatisfy { $0==0 })
        flat.withUnsafeBufferPointer { WaveEQDSPConfigure(dsp,$0.baseAddress!,1) }
        XCTAssertTrue(silence(dsp,9600).allSatisfy { $0==0 })
    }
    func testLimiterAndGeometryChanges() throws {
        for rate in [8000.0,48000,96000,384000] {
            let dsp=try XCTUnwrap(WaveEQDSPCreate(rate));defer { WaveEQDSPDestroy(dsp) }
            WaveEQDSPSetLimiter(dsp,1,0.5)
            WaveEQDSPSetSpectrumEnabled(dsp,0)
            for size: Float in [0,100,25] {
                WaveEQDSPSetSpace(dsp,1,size,10,50,0,size)
                let frames=Int(rate/5)
                let out=render(dsp,[Float](repeating: 0.9,count: frames*2))
                XCTAssertTrue(out.allSatisfy { $0.isFinite && abs($0)<=0.500001 })
            }
        }
    }
}
