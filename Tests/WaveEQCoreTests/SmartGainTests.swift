import XCTest
import WaveEQCore
import WaveEQRealtime

final class SmartGainTests: XCTestCase {
    func testSeparatedBandsNoLongerSumAllBoosts() {
        let settings = EQSettings(gains: [6,0,0,0,0,0,0,0,0,6])
        let peak = SmartGain.estimatedPeakDB(gains: settings.gains,sampleRate: 48000)
        XCTAssertGreaterThanOrEqual(peak,6)
        XCTAssertLessThan(peak,7)
        XCTAssertGreaterThan(settings.inputAttenuationDB,-8)
    }

    func testAdjacentBandsAndPreamp() {
        let settings = EQSettings(gains: EQPreset.bass.gains)
        let peak = SmartGain.estimatedPeakDB(gains: settings.gains,sampleRate: 48000)
        XCTAssertGreaterThan(peak,6)
        XCTAssertLessThan(peak,15)
        let raised = EQSettings(gains: settings.gains,preamp: 6)
        XCTAssertEqual(SmartGain.processingGain(settings: settings,sampleRate: 48000),
                       SmartGain.processingGain(settings: raised,sampleRate: 48000),accuracy: 0.00001)
        let lowered = EQSettings(gains: settings.gains,preamp: -12)
        XCTAssertEqual(SmartGain.attenuationDB(settings: lowered,sampleRate: 48000),0,accuracy: 0.001)
        XCTAssertEqual(SmartGain.processingGain(settings: EQSettings(gains: settings.gains,enabled: false),sampleRate: 48000),1)
    }

    func testAllPresetsStayWithinConservativeBound() {
        for rate in [32000.0,44100,48000,96000,192000] {
            for preset in EQPreset.allCases {
                let peak = SmartGain.estimatedPeakDB(gains: preset.gains,sampleRate: rate)
                XCTAssertTrue(peak.isFinite)
                XCTAssertGreaterThanOrEqual(peak,0)
                XCTAssertLessThanOrEqual(peak,preset.gains.reduce(0){ $0+max(0,$1) })
            }
        }
        XCTAssertEqual(SmartGain.estimatedPeakDB(gains: [0,0,0,0,0,0,0,0,0,12],sampleRate: 32000),0)
        XCTAssertEqual(SmartGain.estimatedPeakDB(gains: [6,0,0,0,0,0,0,0,0,6],sampleRate: .nan),12)
    }

    func testSteadySineAgainstActualDSP() throws {
        let rate = 48000.0
        let settings = EQSettings(gains: EQPreset.bass.gains)
        for frequency in [32.0,48,64,125,250,1000] {
            let dsp = try XCTUnwrap(WaveEQDSPCreate(rate))
            defer { WaveEQDSPDestroy(dsp) }
            settings.gains.withUnsafeBufferPointer {
                WaveEQDSPConfigure(dsp,$0.baseAddress!,SmartGain.processingGain(settings: settings,sampleRate: rate))
            }
            WaveEQDSPSetSpectrumEnabled(dsp,0)
            let frames = 48000
            var input = (0..<frames).flatMap { i -> [Float] in
                let x = Float(0.8*sin(2*Double.pi*frequency*Double(i)/rate))
                return [x,x]
            }
            var output = [Float](repeating: 0,count: input.count)
            let status = input.withUnsafeMutableBufferPointer { a in
                output.withUnsafeMutableBufferPointer { b in
                    WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,UInt32(frames))
                }
            }
            XCTAssertEqual(status,0)
            let steadyPeak = output.suffix(24000).map(abs).max() ?? 0
            XCTAssertLessThan(steadyPeak,0.85,"Frequency \(frequency)")
        }
    }
}
