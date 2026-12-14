import XCTest
import WaveEQCore
import WaveEQRealtime

final class ExciterTests: XCTestCase {
    private func render(_ dsp: OpaquePointer,rate: Double,frequency: Double,amplitude: Float = 0.5,right: Bool = false)->[Float] {
        let n=Int(rate)
        var input=(0..<n).flatMap { i -> [Float] in
            let x=amplitude*Float(sin(2*Double.pi*frequency*Double(i)/rate))
            return [x,right ? x : 0]
        }
        var output=[Float](repeating: 0,count: input.count)
        let status=input.withUnsafeMutableBufferPointer { a in
            output.withUnsafeMutableBufferPointer { b in
                WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,UInt32(n))
            }
        }
        XCTAssertEqual(status,0)
        return output
    }
    private func magnitude(_ samples: [Float],rate: Double,hz: Double)->Double {
        let n=samples.count/2,start=n/2
        var real=0.0,imag=0.0
        for i in start..<n {
            let phase=2*Double.pi*hz*Double(i)/rate
            let x=Double(samples[2*i])
            real+=x*cos(phase);imag+=x*sin(phase)
        }
        return 2*hypot(real,imag)/Double(n-start)
    }
    func testBassGeneratesSecondHarmonicAndNoChannelLeak() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        let dry=render(dsp,rate: 48000,frequency: 100)
        XCTAssertLessThan(magnitude(dry,rate: 48000,hz: 200),0.00001)
        WaveEQDSPSetExciter(dsp,1,1,0,4)
        let wet=render(dsp,rate: 48000,frequency: 100)
        XCTAssertGreaterThan(magnitude(wet,rate: 48000,hz: 200),0.005)
        XCTAssertTrue(stride(from: 1,to: wet.count,by: 2).allSatisfy { wet[$0]==0 })
        WaveEQDSPSetExciter(dsp,0,1,0,4)
        let bypass=render(dsp,rate: 48000,frequency: 100)
        XCTAssertEqual(Array(bypass.suffix(4000)),Array(dry.suffix(4000)))
    }
    func testAirAndLowRateBypass() throws {
        for rate in [16000.0,48000,96000] {
            let dsp=try XCTUnwrap(WaveEQDSPCreate(rate));defer { WaveEQDSPDestroy(dsp) }
            WaveEQDSPSetLimiter(dsp,0,1)
            WaveEQDSPSetExciter(dsp,1,0,1,4)
            let wet=render(dsp,rate: rate,frequency: 3000)
            let harmonic=magnitude(wet,rate: rate,hz: 6000)
            if rate<24000 { XCTAssertLessThan(harmonic,0.00001) }
            else { XCTAssertGreaterThan(harmonic,0.005) }
        }
    }
    func testZeroMixAndLimiter() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        let dry=render(dsp,rate: 48000,frequency: 100)
        WaveEQDSPSetExciter(dsp,1,0,0,4)
        XCTAssertEqual(render(dsp,rate: 48000,frequency: 100),dry)
        WaveEQDSPSetExciter(dsp,1,1,1,4)
        WaveEQDSPSetLimiter(dsp,1,0.5)
        let wet=render(dsp,rate: 48000,frequency: 100,amplitude: 0.9,right: true)
        XCTAssertTrue(wet.allSatisfy { $0.isFinite && abs($0)<=0.500001 })
        var gains=[Float](repeating: 0,count: 10)
        gains.withUnsafeBufferPointer { WaveEQDSPConfigure(dsp,$0.baseAddress!,0) }
        XCTAssertTrue(render(dsp,rate: 48000,frequency: 100).suffix(2000).allSatisfy { $0==0 })
    }
    func testSettingsPersistence() throws {
        var settings=ExciterSettings(enabled: true,bass: 4,air: -1,drive: .nan)
        XCTAssertEqual(settings.bass,1);XCTAssertEqual(settings.air,0);XCTAssertEqual(settings.drive,2)
        settings.setDrive(10);XCTAssertEqual(settings.drive,4)
        XCTAssertEqual(try JSONDecoder().decode(ExciterSettings.self,from: JSONEncoder().encode(settings)),settings)
        XCTAssertFalse(ExciterSettings.airSupported(sampleRate: 16000))
        XCTAssertTrue(ExciterSettings.airSupported(sampleRate: 44100))
    }
}
