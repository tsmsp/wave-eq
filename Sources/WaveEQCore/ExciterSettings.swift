import Foundation

/// Independent of EQ presets. Mix amounts are normalized fractions.
public struct ExciterSettings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public private(set) var bass: Float
    public private(set) var air: Float
    public private(set) var drive: Float

    public init(enabled: Bool = false, bass: Float = 0.25, air: Float = 0.25, drive: Float = 2) {
        self.enabled=enabled
        self.bass=Self.bound(bass,0,1,0.25)
        self.air=Self.bound(air,0,1,0.25)
        self.drive=Self.bound(drive,1,4,2)
    }
    private static func bound(_ x: Float,_ low: Float,_ high: Float,_ fallback: Float)->Float {
        x.isFinite ? min(high,max(low,x)) : fallback
    }
    public mutating func setBass(_ x: Float) { bass=Self.bound(x,0,1,0.25) }
    public mutating func setAir(_ x: Float) { air=Self.bound(x,0,1,0.25) }
    public mutating func setDrive(_ x: Float) { drive=Self.bound(x,1,4,2) }
    public static func airSupported(sampleRate: Double)->Bool {
        sampleRate.isFinite && sampleRate>=24000 && sampleRate<=384000
    }
    private enum CodingKeys: String,CodingKey { case enabled,bass,air,drive }
    public init(from decoder: Decoder) throws {
        let c=try decoder.container(keyedBy: CodingKeys.self)
        self.init(enabled: try c.decode(Bool.self,forKey: .enabled),
                  bass: try c.decode(Float.self,forKey: .bass),
                  air: try c.decode(Float.self,forKey: .air),
                  drive: try c.decode(Float.self,forKey: .drive))
    }
}
