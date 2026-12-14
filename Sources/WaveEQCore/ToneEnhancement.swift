import Foundation

public struct ToneEnhancement: Codable, Equatable, Sendable {
    public var bassEnabled = false
    public var voiceEnabled = false
    public private(set) var bassAmount: Float = 3
    public private(set) var voiceAmount: Float = 3
    public init() {}
    public mutating func setBass(_ value: Float) { bassAmount = Self.bound(value) }
    public mutating func setVoice(_ value: Float) { voiceAmount = Self.bound(value) }
    private static func bound(_ value: Float) -> Float { value.isFinite ? min(6,max(0,value)) : 3 }
    public var bands: [ExpertBand] {
        [ExpertBand(enabled: bassEnabled,type: .lowShelf,frequency: 90,gain: Double(bassAmount)),
         ExpertBand(enabled: voiceEnabled,type: .bell,frequency: 300,gain: -Double(voiceAmount)*0.5,q: 0.8),
         ExpertBand(enabled: voiceEnabled,type: .bell,frequency: 2800,gain: Double(voiceAmount),q: 0.8)]
    }
    public var active: Bool { (bassEnabled && bassAmount > 0) || (voiceEnabled && voiceAmount > 0) }
    // Conservative sum of positive gains; independent of existing EQ and correction headroom.
    public var headroomScalar: Float {
        pow(10,-((bassEnabled ? bassAmount : 0)+(voiceEnabled ? voiceAmount : 0))/20)
    }
    private enum CodingKeys: String,CodingKey { case bassEnabled,voiceEnabled,bassAmount,voiceAmount }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bassEnabled = try c.decode(Bool.self,forKey: .bassEnabled)
        voiceEnabled = try c.decode(Bool.self,forKey: .voiceEnabled)
        setBass(try c.decode(Float.self,forKey: .bassAmount))
        setVoice(try c.decode(Float.self,forKey: .voiceAmount))
    }
}
