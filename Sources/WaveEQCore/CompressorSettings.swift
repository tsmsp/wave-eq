import Foundation

public struct CompressorSettings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public private(set) var threshold: Float
    public private(set) var ratio: Float
    public private(set) var attack: Float
    public private(set) var release: Float
    public private(set) var makeup: Float
    public init(enabled: Bool = false, threshold: Float = -18, ratio: Float = 3,
                attack: Float = 10, release: Float = 150, makeup: Float = 0) {
        self.enabled=enabled
        self.threshold=Self.bound(threshold,-60,0,-18)
        self.ratio=Self.bound(ratio,1,20,3)
        self.attack=Self.bound(attack,1,100,10)
        self.release=Self.bound(release,20,1000,150)
        self.makeup=Self.bound(makeup,0,6,0)
    }
    private static func bound(_ x: Float,_ low: Float,_ high: Float,_ fallback: Float)->Float {
        x.isFinite ? min(high,max(low,x)) : fallback
    }
    public mutating func setThreshold(_ x: Float) { threshold=Self.bound(x,-60,0,-18) }
    public mutating func setRatio(_ x: Float) { ratio=Self.bound(x,1,20,3) }
    public mutating func setAttack(_ x: Float) { attack=Self.bound(x,1,100,10) }
    public mutating func setRelease(_ x: Float) { release=Self.bound(x,20,1000,150) }
    public mutating func setMakeup(_ x: Float) { makeup=Self.bound(x,0,6,0) }
    public func effectiveMakeup(allowed: Bool)->Float { enabled && allowed ? makeup : 0 }
    public func outputDB(_ input: Float)->Float {
        guard enabled else { return input }
        return input<=threshold ? input : threshold+(input-threshold)/ratio
    }
    private enum CodingKeys: String,CodingKey { case enabled,threshold,ratio,attack,release,makeup }
    public init(from decoder: Decoder) throws {
        let c=try decoder.container(keyedBy: CodingKeys.self)
        self.init(enabled: try c.decode(Bool.self,forKey: .enabled),
                  threshold: try c.decode(Float.self,forKey: .threshold),
                  ratio: try c.decode(Float.self,forKey: .ratio),
                  attack: try c.decode(Float.self,forKey: .attack),
                  release: try c.decode(Float.self,forKey: .release),
                  makeup: try c.decode(Float.self,forKey: .makeup))
    }
}
