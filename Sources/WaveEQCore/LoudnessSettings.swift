import Foundation
public struct LoudnessSettings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public private(set) var targetDB: Float
    public init(enabled: Bool = false,targetDB: Float = -20) {
        self.enabled = enabled
        self.targetDB = targetDB.isFinite ? min(-12,max(-30,targetDB)) : -20
    }
    public mutating func setTarget(_ value: Float) { self = LoudnessSettings(enabled: enabled,targetDB: value) }
    private enum CodingKeys: String,CodingKey { case enabled,targetDB }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(enabled: try c.decode(Bool.self,forKey: .enabled),targetDB: try c.decode(Float.self,forKey: .targetDB))
    }
}
