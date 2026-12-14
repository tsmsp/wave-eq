import Foundation

public enum AcousticSpace: String, CaseIterable, Codable, Identifiable, Sendable {
    case smallRoom = "Small Room", emptyRoom = "Empty Room", livingRoom = "Living Room"
    case studio = "Studio", concertHall = "Concert Hall", cathedral = "Cathedral"
    case arena = "Arena", underground = "Underground", tunnel = "Tunnel", vintagePlate = "Vintage Plate"
    public var id: String { rawValue }
    public var parameters: SpaceParameters {
        switch self {
        case .smallRoom: return SpaceParameters(size: 20,decay: 0.4,mix: 15,damping: 65,preDelay: 5)
        case .emptyRoom: return SpaceParameters(size: 35,decay: 1.2,mix: 30,damping: 25,preDelay: 12)
        case .livingRoom: return SpaceParameters(size: 28,decay: 0.65,mix: 20,damping: 75,preDelay: 8)
        case .studio: return SpaceParameters(size: 18,decay: 0.3,mix: 12,damping: 80,preDelay: 3)
        case .concertHall: return SpaceParameters(size: 75,decay: 3.2,mix: 30,damping: 50,preDelay: 25)
        case .cathedral: return SpaceParameters(size: 100,decay: 6.5,mix: 40,damping: 35,preDelay: 45)
        case .arena: return SpaceParameters(size: 95,decay: 4.8,mix: 35,damping: 45,preDelay: 65)
        case .underground: return SpaceParameters(size: 52,decay: 2.6,mix: 32,damping: 78,preDelay: 18)
        case .tunnel: return SpaceParameters(size: 65,decay: 3.8,mix: 35,damping: 20,preDelay: 80)
        case .vintagePlate: return SpaceParameters(size: 44,decay: 2.2,mix: 25,damping: 15,preDelay: 10)
        }
    }
}

public struct SpaceParameters: Codable, Equatable, Sendable {
    public private(set) var size: Float
    public private(set) var decay: Float
    public private(set) var mix: Float
    public private(set) var damping: Float
    public private(set) var preDelay: Float
    public init(size: Float = 20,decay: Float = 0.4,mix: Float = 15,damping: Float = 65,preDelay: Float = 5) {
        self.size=Self.bound(size,0,100,20)
        self.decay=Self.bound(decay,0.2,10,0.4)
        self.mix=Self.bound(mix,0,100,15)
        self.damping=Self.bound(damping,0,100,65)
        self.preDelay=Self.bound(preDelay,0,100,5)
    }
    private static func bound(_ x: Float,_ low: Float,_ high: Float,_ fallback: Float)->Float {
        x.isFinite ? min(high,max(low,x)) : fallback
    }
    public mutating func setSize(_ x: Float) { size=Self.bound(x,0,100,20) }
    public mutating func setDecay(_ x: Float) { decay=Self.bound(x,0.2,10,0.4) }
    public mutating func setMix(_ x: Float) { mix=Self.bound(x,0,100,15) }
    public mutating func setDamping(_ x: Float) { damping=Self.bound(x,0,100,65) }
    public mutating func setPreDelay(_ x: Float) { preDelay=Self.bound(x,0,100,5) }
    private enum CodingKeys: String,CodingKey { case size,decay,mix,damping,preDelay }
    public init(from decoder: Decoder) throws {
        let c=try decoder.container(keyedBy: CodingKeys.self)
        self.init(size: try c.decode(Float.self,forKey: .size),decay: try c.decode(Float.self,forKey: .decay),
                  mix: try c.decode(Float.self,forKey: .mix),damping: try c.decode(Float.self,forKey: .damping),
                  preDelay: try c.decode(Float.self,forKey: .preDelay))
    }
}
public struct AcousticSpaceSettings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public private(set) var preset: AcousticSpace
    public var parameters: SpaceParameters
    public init(enabled: Bool = false,preset: AcousticSpace = .smallRoom,parameters: SpaceParameters? = nil) {
        self.enabled=enabled;self.preset=preset;self.parameters=parameters ?? preset.parameters
    }
    public var customized: Bool { parameters != preset.parameters }
    public mutating func select(_ preset: AcousticSpace) {
        self.preset=preset;parameters=preset.parameters
    }
    public mutating func reset() { parameters=preset.parameters }
}
