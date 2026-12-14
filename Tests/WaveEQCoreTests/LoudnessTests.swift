import XCTest
import WaveEQCore
import WaveEQRealtime

final class LoudnessTests: XCTestCase {
    func testBoundsAndPersistence() throws {
        XCTAssertEqual(LoudnessSettings(targetDB: -100).targetDB,-30)
        XCTAssertEqual(LoudnessSettings(targetDB: 0).targetDB,-12)
        let s = LoudnessSettings(enabled: true,targetDB: -24)
        XCTAssertEqual(try JSONDecoder().decode(LoudnessSettings.self,from: JSONEncoder().encode(s)),s)
    }
    func testAttenuationAndBypass() throws {
        let dsp = try XCTUnwrap(WaveEQDSPCreate(48000))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetSpectrumEnabled(dsp,0)
        WaveEQDSPSetLoudness(dsp,1,-20)
        var input = [Float](repeating: 0.5,count: 4800*2)
        var output = input
        func render(_ blocks: Int) {
            for _ in 0..<blocks {
                XCTAssertEqual(input.withUnsafeMutableBufferPointer { a in
                    output.withUnsafeMutableBufferPointer { b in
                        WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,4800)
                    }
                },0)
            }
        }
        render(40)
        XCTAssertEqual(output.last!,0.1,accuracy: 0.01)
        WaveEQDSPSetLoudness(dsp,0,-20)
        render(20)
        XCTAssertEqual(output.last!,0.5,accuracy: 0.001)
        WaveEQDSPSetLoudness(dsp,1,-20)
        input = [Float](repeating: 0.02,count: input.count)
        render(20)
        XCTAssertEqual(output.last!,0.02,accuracy: 0.0001)
        input = [Float](repeating: 0,count: input.count)
        render(2)
        XCTAssertTrue(output.allSatisfy { $0 == 0 })
    }
}
