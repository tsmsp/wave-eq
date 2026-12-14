import XCTest
import WaveEQCore
import WaveEQRealtime

final class RealtimeDSPTests: XCTestCase {
    func testStereoBalanceAndSpectrum() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetBalance(dsp, 1)
        let n = 8192
        var input = (0..<n).flatMap { i -> [Float] in
            let x = Float(0.4*sin(2*Double.pi*1000*Double(i)/48000))
            return [x,x]
        }
        var output = [Float](repeating: 0, count: n*2)
        let status = input.withUnsafeMutableBufferPointer { a in
            output.withUnsafeMutableBufferPointer { b in
                WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,UInt32(n))
            }
        }
        XCTAssertEqual(status,0)
        XCTAssertEqual(output[(n-10)*2],0,accuracy: 0.0001)
        XCTAssertEqual(output[(n-10)*2+1],input[(n-10)*2+1],accuracy: 0.0001)
        var peak: Float = 0, rms: Float = 0
        var bands = [Float](repeating: 0,count: AudioMeter.bandCount)
        let available = bands.withUnsafeMutableBufferPointer {
            WaveEQDSPReadMeter(dsp,&peak,&rms,$0.baseAddress!)
        }
        XCTAssertEqual(available,1)
        XCTAssertEqual(peak,0.4,accuracy: 0.01)
        XCTAssertGreaterThan(rms,0.05)
        let expected = Int(16*log(1000.0/25)/log(20000.0/25))
        XCTAssertEqual(bands.firstIndex(of: bands.max()!),expected)
    }
    func testSpectrumOffKeepsAudioAndMeters() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetSpectrumEnabled(dsp,0)
        var input = [Float](repeating: 0.25,count: 8192*2)
        var output = [Float](repeating: 0,count: input.count)
        func render() {
            let status = input.withUnsafeMutableBufferPointer { a in
                output.withUnsafeMutableBufferPointer { b in
                    WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,8192)
                }
            }
            XCTAssertEqual(status,0)
        }
        render()
        XCTAssertEqual(output.last!,0.25,accuracy: 0.0001)
        var peak: Float = 0, rms: Float = 0
        var bands = [Float](repeating: 1,count: AudioMeter.bandCount)
        let available = bands.withUnsafeMutableBufferPointer {
            WaveEQDSPReadMeter(dsp,&peak,&rms,$0.baseAddress!)
        }
        XCTAssertEqual(available,1)
        XCTAssertEqual(peak,0.25,accuracy: 0.001)
        XCTAssertGreaterThan(rms,0)
        XCTAssertTrue(bands.allSatisfy { $0 == 0 })
        WaveEQDSPSetSpectrumEnabled(dsp,1)
        for i in 0..<8192 {
            let x = Float(0.4*sin(2*Double.pi*1000*Double(i)/48000))
            input[2*i]=x; input[2*i+1]=x
        }
        render()
        _ = bands.withUnsafeMutableBufferPointer { WaveEQDSPReadMeter(dsp,&peak,&rms,$0.baseAddress!) }
        XCTAssertGreaterThan(bands.max() ?? 0,0.1)
    }
    func testMeterEnvelopeAndSilence() {
        XCTAssertEqual(AudioMeter.db(0),-60)
        XCTAssertEqual(AudioMeter.normalized(1),1)
        let combined = AudioMeter.envelope([AudioMeter(peak: 0.4,rms: 0.1,bands: [0.3]),AudioMeter(peak: 0.2,rms: 0.2,bands: [0.1,0.5])])
        XCTAssertEqual(combined.peak,0.4)
        XCTAssertEqual(combined.rms,0.2)
        XCTAssertEqual(Array(combined.bands.prefix(2)),[0.3,0.5])
    }
}
