import XCTest
@testable import WaveEQCore

final class EQSettingsTests: XCTestCase {
    func testFlatAndBypass() {
        var settings = EQSettings()
        XCTAssertEqual(settings.gains.count, 10)
        XCTAssertEqual(settings.inputScalar, 1)
        settings.setGain(12, at: 0)
        settings.enabled = false
        XCTAssertEqual(settings.inputScalar, 1)
    }

    func testGainBoundsAndHeadroom() {
        var settings = EQSettings()
        settings.setGain(100, at: 0)
        settings.setGain(-100, at: 1)
        settings.setGain(.nan, at: 2)
        settings.setGain(5, at: 99)
        settings.setPreamp(6)
        XCTAssertEqual(Array(settings.gains.prefix(3)), [12, -12, 0])
        XCTAssertGreaterThanOrEqual(settings.inputAttenuationDB, -18)
        XCTAssertLessThan(settings.inputAttenuationDB, -6)
        XCTAssertEqual(settings.inputScalar, pow(10,settings.inputAttenuationDB/20), accuracy: 0.000001)
    }

    func testPresetsAndPersistence() throws {
        for preset in EQPreset.allCases {
            let original = EQSettings(gains: preset.gains, preamp: -2)
            XCTAssertEqual(original.gains.count, 10)
            let restored = try JSONDecoder().decode(EQSettings.self, from: JSONEncoder().encode(original))
            XCTAssertEqual(restored, original)
        }
        let invalid = Data("{\"gains\":[99],\"preamp\":99,\"enabled\":true}".utf8)
        let restored = try JSONDecoder().decode(EQSettings.self, from: invalid)
        XCTAssertEqual(restored.gains, Array(repeating: 0, count: 10))
        XCTAssertEqual(restored.preamp, 12)
    }
}
