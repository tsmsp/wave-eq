import XCTest
import WaveEQCore

final class MixerRoutingTests: XCTestCase {
    func testVolumeChangesDoNotRebuildActiveChannels() {
        let candidates: [String:[UInt32]] = ["chrome":[10,11],"music":[20]]
        let active: Set<String> = ["chrome","music"]
        let initial = MixerRouting.selected(candidates: candidates,active: active,previous: [:],volumes: [:],own: [])
        XCTAssertTrue(initial.isEmpty)
        let dedicated = MixerRouting.selected(candidates: candidates,active: active,previous: initial,volumes: ["chrome":0.5],own: [])
        XCTAssertEqual(dedicated,["chrome":[10,11]])
        for volume: Float in [0.5,0,1] {
            XCTAssertEqual(MixerRouting.selected(candidates: candidates,active: active,previous: dedicated,volumes: ["chrome":volume],own: []),dedicated)
        }
        XCTAssertEqual(MixerRouting.selected(candidates: candidates,active: ["music"],previous: dedicated,volumes: [:],own: []),dedicated)
    }
    func testDisjointMembershipAndPriority() {
        let candidates: [String:[UInt32]] = ["a":[1,2],"b":[2,3]]
        let selected = MixerRouting.selected(candidates: candidates,active: ["a","b"],previous: ["b":[2]],volumes: ["a":0.7,"b":0.5],own: [3],limit: 2)
        XCTAssertEqual(selected,["a":[1],"b":[2]])
        XCTAssertEqual(MixerRouting.selected(candidates: candidates,active: ["a","b"],previous: [:],volumes: ["b":0.5],own: [3],limit: 1),["b":[2]])
    }
    func testCenterDetent() {
        XCTAssertEqual(StereoBalance.centered(0.04),0)
        XCTAssertEqual(StereoBalance.centered(-0.04),0)
        XCTAssertEqual(StereoBalance.centered(0.2),0.2)
        XCTAssertEqual(StereoBalance.centered(-2),-1)
    }
}
