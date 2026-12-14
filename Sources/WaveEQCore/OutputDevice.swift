import Foundation

public struct OutputDevice: Identifiable, Equatable, Sendable {
    public let id: String
    public let objectID: UInt32
    public let name: String
    public init(id: String, objectID: UInt32, name: String) {
        self.id = id
        self.objectID = objectID
        self.name = name
    }
}

public enum OutputSelection {
    // Empty UID follows the system default. Never use a stale HAL object ID.
    public static func resolve(uid: String, devices: [OutputDevice]) -> OutputDevice? {
        guard !uid.isEmpty else { return nil }
        return devices.first { $0.id == uid }
    }
    public static func availableUID(_ uid: String, devices: [OutputDevice]) -> String {
        resolve(uid: uid, devices: devices)?.id ?? ""
    }
}
