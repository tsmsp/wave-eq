import XCTest
import WaveEQCore
import WaveEQRealtime

final class HeadphoneCorrectionTests: XCTestCase {
    let example="Preamp: -3 dB\nFilter 1: ON PK Fc 100 Hz Gain 3 dB Q 1.41\nFilter 2: ON HSC Fc 6000 Hz Gain -2 dB Q 0.7"
    func testImportAndPersistence() throws {
        let p=try HeadphoneCorrection(name: "Test only",source: example)
        XCTAssertFalse(p.enabled)
        XCTAssertEqual(p.bands.count,2)
        XCTAssertEqual(p.preamp,-3)
        XCTAssertEqual(p.bands[1].type,.highShelf)
        XCTAssertEqual(p.filters(sampleRate: 48000),[])
        XCTAssertEqual(try JSONDecoder().decode(HeadphoneCorrection.self,from: JSONEncoder().encode(p)),p)
    }
    func testRejectsInvalidAndExcessFilters() {
        for source in ["Preamp: +3 dB\nFilter 1: ON PK Fc 100 Hz Gain 3 dB Q 1",
                       "Filter 1: ON PK Fc 100 Hz Gain 99 dB Q 1",
                       "Filter 1: ON XX Fc 100 Hz Gain 3 dB Q 1",
                       "Filter 1: ON PK Fc 100 Hz Gain 3 dB Q nan",
                       "Filter 1: OFF",
                       (1...11).map { "Filter \($0): ON PK Fc 100 Hz Gain 3 dB Q 1" }.joined(separator: "\n")] {
            XCTAssertThrowsError(try HeadphoneCorrection(name: "Test",source: source))
        }
    }
    func testUIDAndHeadroom() throws {
        let p=try HeadphoneCorrection(name: "Test",source: example,enabled: true)
        XCTAssertEqual(HeadphoneCorrection.active(uid: "a",profiles: ["a":p]),p)
        XCTAssertNil(HeadphoneCorrection.active(uid: "b",profiles: ["a":p]))
        XCTAssertNil(HeadphoneCorrection.active(uid: nil,profiles: ["a":p]))
        XCTAssertLessThanOrEqual(p.attenuationDB(sampleRate: 48000),-3)
        XCTAssertTrue(p.filters(sampleRate: 48000).allSatisfy { $0.stable })
    }
    func testTwentySlotDSPAndLegacyReset() throws {
        let dsp=try XCTUnwrap(WaveEQDSPCreate(48000));defer { WaveEQDSPDestroy(dsp) }
        WaveEQDSPSetLimiter(dsp,0,1)
        WaveEQDSPSetSpectrumEnabled(dsp,0)
        let filter=ExpertEQ.coefficients(ExpertBand(frequency: 1000,gain: 6),sampleRate: 48000)
        let coefficients=(Array(repeating: ExpertBiquad.identity,count: 19)+[filter]).flatMap { $0.values }
        coefficients.withUnsafeBufferPointer { WaveEQDSPConfigureBiquads(dsp,$0.baseAddress,20,1) }
        func peak()->Float {
            var input=(0..<48000).flatMap { i -> [Float] in
                let x=Float(0.1*sin(2*Double.pi*1000*Double(i)/48000))
                return [x,x]
            }
            var output=[Float](repeating: 0,count: input.count)
            let status=input.withUnsafeMutableBufferPointer { a in
                output.withUnsafeMutableBufferPointer { b in
                    WaveEQDSPProcessStereo(dsp,a.baseAddress!,b.baseAddress!,48000)
                }
            }
            XCTAssertEqual(status,0)
            return output.suffix(12000).map(abs).max() ?? 0
        }
        XCTAssertEqual(peak(),0.199526,accuracy: 0.002)
        let flat=[Float](repeating: 0,count: 10)
        flat.withUnsafeBufferPointer { WaveEQDSPConfigure(dsp,$0.baseAddress!,1) }
        XCTAssertEqual(peak(),0.1,accuracy: 0.002)
    }
}
