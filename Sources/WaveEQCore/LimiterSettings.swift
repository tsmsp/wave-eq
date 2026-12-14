import Foundation

public struct LimiterSettings: Equatable, Codable, Sendable {
    public var enabled: Bool
    public private(set) var ceilingDB: Float
    public init(enabled: Bool = true, ceilingDB: Float = -1) {
        self.enabled = enabled
        self.ceilingDB = Self.clamp(ceilingDB)
    }
    private static func clamp(_ value: Float) -> Float {
        value.isFinite ? min(0,max(-12,value)) : -1
    }
    public mutating func setCeiling(_ value: Float) { ceilingDB = Self.clamp(value) }
    public var linearCeiling: Float { pow(10,ceilingDB/20) }
    private enum CodingKeys: String, CodingKey { case enabled, ceilingDB }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(enabled: try c.decode(Bool.self,forKey: .enabled),
                  ceilingDB: try c.decode(Float.self,forKey: .ceilingDB))
    }
}
