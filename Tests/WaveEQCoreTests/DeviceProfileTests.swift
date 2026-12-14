import XCTest
import WaveEQCore

final class DeviceProfileTests: XCTestCase {
    func testSnapshotNormalizesAndExcludesMakeup() {
        let snapshot=DeviceProfileSettings(graphic: EQSettings(gains: EQPreset.rock.gains),
            expert: EQSettings(expertBands: ExpertEQ.flat),mode: "Expert",balance: 0.03,
            stereo: StereoSettings(enabled: true,width: 1.2),
            compressor: CompressorSettings(enabled: true,makeup: 6),
            exciter: ExciterSettings(enabled: true))
        XCTAssertEqual(snapshot.graphic.gains,EQPreset.rock.gains)
        XCTAssertEqual(snapshot.activeEQ.expertBands,ExpertEQ.flat)
        XCTAssertEqual(snapshot.balance,0)
        XCTAssertEqual(snapshot.compressor.makeup,0)
        XCTAssertTrue(snapshot.compressor.enabled)
        XCTAssertTrue(snapshot.exciter.enabled)
        let malformed=DeviceProfileSettings(graphic: EQSettings(expertBands: ExpertEQ.flat),
                                             expert: EQSettings(),mode: "unknown")
        XCTAssertNil(malformed.graphic.expertBands)
        XCTAssertNotNil(malformed.expert.expertBands)
        XCTAssertEqual(malformed.mode,"Advanced")
    }
    func testExactUIDWithSameDeviceNames() {
        let a=DeviceProfile(id: "uid-a",name: "Headphones",settings: DeviceProfileSettings(graphic: EQSettings(gains: EQPreset.bass.gains)))
        let b=DeviceProfile(id: "uid-b",name: "Headphones",settings: DeviceProfileSettings(graphic: EQSettings(gains: EQPreset.rock.gains)))
        let profiles=[a.id:a,b.id:b]
        XCTAssertEqual(DeviceProfileRecall.resolve(uid: b.id,previousUID: a.id,automatic: true,profiles: profiles),b.settings)
        XCTAssertEqual(DeviceProfileRecall.resolve(uid: a.id,previousUID: b.id,automatic: true,profiles: profiles),a.settings)
    }
    func testNeutralFallbackAndNoRepeatedRecall() {
        let p=DeviceProfile(id: "a",name: "A",settings: DeviceProfileSettings(mode: "Expert"))
        let bank=[p.id:p]
        XCTAssertEqual(DeviceProfileRecall.resolve(uid: "b",previousUID: "a",automatic: true,profiles: bank),DeviceProfileSettings())
        XCTAssertNil(DeviceProfileRecall.resolve(uid: "a",previousUID: "a",automatic: true,profiles: bank))
        XCTAssertNil(DeviceProfileRecall.resolve(uid: "a",previousUID: nil,automatic: false,profiles: bank))
        XCTAssertNil(DeviceProfileRecall.resolve(uid: nil,previousUID: "a",automatic: true,profiles: bank))
        XCTAssertNil(DeviceProfileRecall.resolve(uid: "a",previousUID: nil,automatic: true,profiles: [:]))
        XCTAssertEqual(DeviceProfileRecall.resolve(uid: "a",previousUID: nil,automatic: true,profiles: bank),p.settings)
    }
    func testPersistenceAndIndependentBanks() throws {
        var expert=EQSettings(expertBands: ExpertEQ.flat)
        expert.setExpertBand(ExpertBand(type: .notch,frequency: 130,q: 5),at: 0)
        let p=DeviceProfile(id: "stable-uid",name: "USB",settings: DeviceProfileSettings(
            graphic: EQSettings(gains: EQPreset.jazz.gains),expert: expert,mode: "Expert"))
        let bank=[p.id:p]
        let restored=try JSONDecoder().decode([String:DeviceProfile].self,from: JSONEncoder().encode(bank))
        XCTAssertEqual(bank,restored)
        XCTAssertEqual(restored[p.id]?.settings.expert,expert)
        XCTAssertEqual(restored[p.id]?.settings.graphic.gains,EQPreset.jazz.gains)
    }
}
