import XCTest
@testable import WaveEQCore

final class PresetProfileTests: XCTestCase {
    func testFactorySelectionAndBypass() {
        for preset in EQPreset.allCases {
            let settings = EQSettings(gains: preset.gains, enabled: false)
            XCTAssertEqual(PresetSelection.resolve(nil, settings: settings, profiles: []), PresetSelection.builtinID(preset))
        }
    }
    func testManualSelectionAndSavedProfile() throws {
        let settings = EQSettings(gains: EQPreset.rock.gains, preamp: -3)
        let profile = PresetProfile(name: "My Rock", settings: settings)
        let restored = try JSONDecoder().decode(PresetProfile.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(restored, profile)
        XCTAssertEqual(PresetSelection.resolve(profile.selectionID, settings: settings, profiles: [restored]), profile.selectionID)
        XCTAssertEqual(PresetSelection.resolve(profile.selectionID, settings: EQSettings(), profiles: [restored]), PresetSelection.builtinID(.flat))
        XCTAssertEqual(PresetSelection.resolve(PresetSelection.custom, settings: EQSettings(), profiles: []), PresetSelection.custom)
    }
    func testBasicToneGroups() {
        let original = EQSettings(gains: EQPreset.rock.gains)
        let updated = ToneGroup.bass.applying(5, to: original)
        XCTAssertEqual(Array(updated.gains.prefix(4)), [5,5,5,5])
        XCTAssertEqual(Array(updated.gains.dropFirst(4)), Array(original.gains.dropFirst(4)))
        XCTAssertEqual(ToneGroup.bass.value(in: updated), 5)
        XCTAssertEqual(ToneGroup.allCases.flatMap { Array($0.indices) }, Array(0..<10))
    }
}
