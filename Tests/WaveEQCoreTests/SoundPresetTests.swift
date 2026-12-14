import XCTest
import Foundation
@testable import WaveEQCore

final class SoundPresetTests: XCTestCase {
    func testRoundTrip() throws {
        var s = SoundSnapshot()
        s.echo = EchoDelaySettings(enabled: true,preset: .pingPong)
        s.space = AcousticSpaceSettings(enabled: true,preset: .cathedral)
        s.compressor = CompressorSettings(enabled: true,ratio: 5)
        s.mode = "Expert"
        let p = SoundPreset(name: "Custom",snapshot: s)
        let imported = try SoundPresetFile.decode(SoundPresetFile.encode(p))
        XCTAssertEqual(imported.snapshot,s)
        XCTAssertEqual(imported.name,p.name)
        XCTAssertNotEqual(imported.id,p.id)
    }
    func testSelectionTracksActualSound() {
        let id = SoundPresetSelection.factoryID(.rock)
        var current = SoundPresetSelection.factorySnapshot(.rock)
        XCTAssertEqual(SoundPresetSelection.resolve(id,current: current,presets: []),id)
        current.echo.enabled = true
        XCTAssertEqual(SoundPresetSelection.resolve(id,current: current,presets: []),SoundPresetSelection.custom)
        var p = SoundPreset(name: "Saved",snapshot: current)
        let userID = SoundPresetSelection.userID(p)
        p.name = "Renamed"
        XCTAssertEqual(SoundPresetSelection.resolve(userID,current: current,presets: [p]),userID)
        XCTAssertEqual(SoundPresetSelection.resolve(userID,current: current,presets: []),SoundPresetSelection.custom)
    }
    func testDuplicate() {
        let p = SoundPreset(name: "Original",snapshot: SoundSnapshot(),favorite: true)
        let copy = p.duplicate(name: "Copy")
        XCTAssertNotEqual(p.id,copy.id)
        XCTAssertEqual(p.snapshot,copy.snapshot)
        XCTAssertFalse(copy.favorite)
    }
    func testInvalidMode() throws {
        var s = SoundSnapshot(); s.mode = "Invalid"
        XCTAssertThrowsError(try SoundPresetFile.decode(SoundPresetFile.encode(SoundPreset(name: "Invalid",snapshot: s))))
    }
    func testInvalidPayload() {
        XCTAssertThrowsError(try SoundPresetFile.decode(Data("{}".utf8)))
        XCTAssertThrowsError(try SoundPresetFile.decode(Data(repeating: 0,count: 65537)))
    }
    func testPersistenceRoundTrip() throws {
        let p = SoundPreset(name: "Saved",snapshot: SoundSnapshot(),favorite: true)
        XCTAssertEqual(try JSONDecoder().decode([SoundPreset].self,from: JSONEncoder().encode([p])),[p])
    }
}
