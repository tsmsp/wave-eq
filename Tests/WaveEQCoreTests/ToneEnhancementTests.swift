import XCTest
import Foundation
@testable import WaveEQCore

final class ToneEnhancementTests: XCTestCase {
    func testDefaultsAndBounds() {
        var s = ToneEnhancement()
        XCTAssertFalse(s.active)
        XCTAssertEqual(s.headroomScalar,1)
        s.setBass(100); s.setVoice(-1)
        XCTAssertEqual(s.bassAmount,6)
        XCTAssertEqual(s.voiceAmount,0)
    }
    func testBassResponse() {
        var s = ToneEnhancement(); s.bassEnabled = true
        let f = s.bands.map { ExpertEQ.coefficients($0,sampleRate: 48000) }
        XCTAssertGreaterThan(ExpertEQ.responseDB(f,frequency: 30,sampleRate: 48000),2)
        XCTAssertLessThan(abs(ExpertEQ.responseDB(f,frequency: 3000,sampleRate: 48000)),0.1)
    }
    func testVoiceResponseAndHeadroom() {
        var s = ToneEnhancement(); s.voiceEnabled = true; s.bassEnabled = true
        let f = s.bands.map { ExpertEQ.coefficients($0,sampleRate: 48000) }
        XCTAssertGreaterThan(ExpertEQ.responseDB(f,frequency: 2800,sampleRate: 48000),2)
        XCTAssertLessThan(ExpertEQ.responseDB(f,frequency: 300,sampleRate: 48000),0)
        XCTAssertEqual(s.headroomScalar,0.501187,accuracy: 0.0001)
        for hz in stride(from: 20.0,through: 20000,by: 20) {
            XCTAssertLessThanOrEqual(ExpertEQ.responseDB(f,frequency: hz,sampleRate: 48000)+20*log10(Double(s.headroomScalar)),0.01)
        }
    }
    func testSnapshotRoundTrip() throws {
        var s = SoundSnapshot(); s.enhancement.bassEnabled = true
        let p = SoundPreset(name: "Bass",snapshot: s)
        XCTAssertEqual(try SoundPresetFile.decode(SoundPresetFile.encode(p)).snapshot,s)
    }
    func testLegacySnapshot() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(SoundSnapshot())) as? [String:Any])
        json.removeValue(forKey: "enhancement")
        let decoded = try JSONDecoder().decode(SoundSnapshot.self,from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(decoded.enhancement,ToneEnhancement())
    }
}
