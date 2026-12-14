import XCTest
import WaveEQCore
import WaveEQRealtime

final class ExpertEQTests: XCTestCase {
    func testFilterResponses() {
        let rate=48000.0
        for type in ExpertFilterType.allCases {
            let band=ExpertBand(type: type,frequency: 1000,gain: 6,q: 0.70710678)
            let filter=ExpertEQ.coefficients(band,sampleRate: rate)
            XCTAssertTrue(filter.stable)
            func db(_ hz: Double)->Double { ExpertEQ.responseDB([filter],frequency: hz,sampleRate: rate) }
            switch type {
            case .bell: XCTAssertEqual(db(1000),6,accuracy: 0.001)
            case .lowShelf: XCTAssertEqual(db(0),6,accuracy: 0.001); XCTAssertEqual(db(24000),0,accuracy: 0.001)
            case .highShelf: XCTAssertEqual(db(0),0,accuracy: 0.001); XCTAssertEqual(db(24000),6,accuracy: 0.001)
            case .lowPass: XCTAssertEqual(db(1000),-3.0103,accuracy: 0.001); XCTAssertLessThan(db(10000),-35)
            case .highPass: XCTAssertEqual(db(1000),-3.0103,accuracy: 0.001); XCTAssertLessThan(db(100),-35)
            case .notch: XCTAssertLessThan(db(1000),-100); XCTAssertGreaterThan(db(100),-1)
            }
        }
    }
    func testBoundsAndStability() {
        for rate in [8000.0,44100,48000,96000,384000] {
            for type in ExpertFilterType.allCases {
                for frequency in [20.0,1000,20000] {
                    for q in [0.2,10.0] {
                        let band=ExpertBand(type: type,frequency: frequency,gain: 12,q: q)
                        XCTAssertTrue(ExpertEQ.coefficients(band,sampleRate: rate).stable)
                    }
                }
            }
        }
        XCTAssertEqual(ExpertEQ.coefficients(ExpertBand(frequency: 20000,gain: 6),sampleRate: 32000),.identity)
        XCTAssertEqual(ExpertEQ.coefficients(ExpertBand(enabled: false,type: .notch),sampleRate: 48000),.identity)
        XCTAssertEqual(ExpertBand(frequency: .nan,gain: 99,q: 0).gain,12)
    }
    func testPersistenceAndLegacyPresets() throws {
        let old=Data(#"{"gains":[0,0,0,0,0,0,0,0,0,0],"preamp":0,"enabled":true}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(EQSettings.self,from: old).expertBands)
        var settings=EQSettings(expertBands: ExpertEQ.flat)
        settings.setExpertBand(ExpertBand(type: .notch,frequency: 120,q: 8),at: 0)
        let restored=try JSONDecoder().decode(EQSettings.self,from: JSONEncoder().encode(settings))
        XCTAssertEqual(settings,restored)
        XCTAssertEqual(PresetSelection.resolve(nil,settings: settings,profiles: []),PresetSelection.custom)
        let profile=PresetProfile(name: "Expert",settings: settings)
        XCTAssertFalse(profile.matches(EQSettings()))
        XCTAssertEqual(PresetSelection.resolve(profile.selectionID,settings: settings,profiles: [profile]),profile.selectionID)
    }
    func testSmartGainResonantPass() {
        var bands=ExpertEQ.flat
        bands[0]=ExpertBand(type: .lowPass,frequency: 1000,q: 8)
        let settings=EQSettings(expertBands: bands)
        XCTAssertLessThan(SmartGain.attenuationDB(settings: settings,sampleRate: 48000),-17)
        XCTAssertEqual(SmartGain.processingGain(settings: EQSettings(enabled: false,expertBands: bands),sampleRate: 48000),1)
    }
    func testActualDSPAndTransition() throws {
        let rate=48000.0
        let dsp=try XCTUnwrap(WaveEQDSPCreate(rate))
        defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        WaveEQDSPSetSpectrumEnabled(dsp,0)
        func render(_ hz: Double)->[Float] {
            let n=48000
            var input=(0..<n).flatMap { i -> [Float] in
                let x=Float(0.1*sin(2*Double.pi*hz*Double(i)/rate))
                return [x,x]
            }
            var output=[Float](repeating: 0,count: n*2)
            let status=input.withUnsafeMutableBufferPointer { a in
                output.withUnsafeMutableBufferPointer { b in
                    WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,UInt32(n))
                }
            }
            XCTAssertEqual(status,0)
            return output
        }
        let coefficients=ExpertEQ.coefficients(ExpertBand(type: .bell,frequency: 1000,gain: 6),sampleRate: rate).values
        coefficients.withUnsafeBufferPointer { WaveEQDSPConfigureBiquads(dsp,$0.baseAddress,1,1) }
        let boosted=render(1000)
        XCTAssertEqual(boosted.suffix(12000).map(abs).max() ?? 0,0.199526,accuracy: 0.002)
        let notch=ExpertEQ.coefficients(ExpertBand(type: .notch,frequency: 1000,q: 4),sampleRate: rate).values
        notch.withUnsafeBufferPointer { WaveEQDSPConfigureBiquads(dsp,$0.baseAddress,1,1) }
        let cut=render(1000)
        XCTAssertTrue(cut.allSatisfy { $0.isFinite })
        XCTAssertLessThan(cut.suffix(12000).map(abs).max() ?? 1,0.001)
        let flat=[Float](repeating: 0,count: 10)
        flat.withUnsafeBufferPointer { WaveEQDSPConfigure(dsp,$0.baseAddress!,1) }
        XCTAssertEqual(render(1000).suffix(12000).map(abs).max() ?? 0,0.1,accuracy: 0.001)
    }
}
