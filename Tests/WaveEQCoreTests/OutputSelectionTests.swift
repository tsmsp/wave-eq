import XCTest
import WaveEQCore

final class OutputSelectionTests: XCTestCase {
    func testDefaultAndDisconnectedSelection() {
        let devices = [OutputDevice(id: "speakers",objectID: 11,name: "Speakers")]
        XCTAssertNil(OutputSelection.resolve(uid: "",devices: devices))
        XCTAssertEqual(OutputSelection.availableUID("headphones",devices: devices),"")
        XCTAssertEqual(OutputSelection.availableUID("speakers",devices: devices),"speakers")
    }
    func testResolveCurrentObjectIDByUID() {
        let old = [OutputDevice(id: "usb",objectID: 21,name: "USB")]
        let new = [OutputDevice(id: "usb",objectID: 45,name: "USB")]
        XCTAssertEqual(OutputSelection.resolve(uid: "usb",devices: old)?.objectID,21)
        XCTAssertEqual(OutputSelection.resolve(uid: "usb",devices: new)?.objectID,45)
    }
}
