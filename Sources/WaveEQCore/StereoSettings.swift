import Foundation

/// Independent of EQ presets. Width 1 and crossfeed 0 are transparent.
public struct StereoSettings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var mono: Bool
    public private(set) var width: Float
    public private(set) var crossfeed: Float

    public init(enabled: Bool = false, mono: Bool = false, width: Float = 1, crossfeed: Float = 0) {
        self.enabled = enabled
        self.mono = mono
        self.width = Self.bound(width,0,1.5,1)
        self.crossfeed = Self.bound(crossfeed,0,0.35,0)
    }
    private static func bound(_ x: Float,_ low: Float,_ high: Float,_ fallback: Float) -> Float {
        x.isFinite ? min(high,max(low,x)) : fallback
    }
    public mutating func setWidth(_ x: Float) { width = Self.bound(x,0,1.5,1) }
    public mutating func setCrossfeed(_ x: Float) { crossfeed = Self.bound(x,0,0.35,0) }
    public var effectiveWidth: Float { !enabled ? 1 : (mono ? 0 : width) }
    public var effectiveCrossfeed: Float { enabled && !mono ? crossfeed : 0 }
    private enum CodingKeys: String,CodingKey { case enabled,mono,width,crossfeed }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(enabled: try c.decode(Bool.self,forKey: .enabled),
                  mono: try c.decode(Bool.self,forKey: .mono),
                  width: try c.decode(Float.self,forKey: .width),
                  crossfeed: try c.decode(Float.self,forKey: .crossfeed))
    }
}
