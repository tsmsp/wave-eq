import Foundation

public enum EchoPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case slapback = "Slapback", tape = "Tape Echo", digital = "Digital Delay"
    case pingPong = "Ping Pong", long = "Long Echo", dub = "Dub Echo"
    public var id: String { rawValue }
    public var parameters: EchoParameters {
        switch self {
        case .slapback: return .init(time: 100,feedback: 0,mix: 22,damping: 20)
        case .tape: return .init(time: 280,feedback: 40,mix: 25,damping: 65)
        case .digital: return .init(time: 375,feedback: 30,mix: 30,damping: 0)
        case .pingPong: return .init(time: 300,feedback: 50,mix: 35,damping: 20,pingPong: true)
        case .long: return .init(time: 750,feedback: 45,mix: 35,damping: 30)
        case .dub: return .init(time: 500,feedback: 70,mix: 40,damping: 80,pingPong: true)
        }
    }
}

public struct EchoParameters: Codable, Equatable, Sendable {
    public private(set) var time: Float
    public private(set) var feedback: Float
    public private(set) var mix: Float
    public private(set) var damping: Float
    public var pingPong: Bool
    public init(time: Float = 100,feedback: Float = 0,mix: Float = 22,damping: Float = 20,pingPong: Bool = false) {
        self.time=Self.bound(time,20,1000,100)
        self.feedback=Self.bound(feedback,0,80,0)
        self.mix=Self.bound(mix,0,100,22)
        self.damping=Self.bound(damping,0,100,20)
        self.pingPong=pingPong
    }
    private static func bound(_ x: Float,_ low: Float,_ high: Float,_ fallback: Float)->Float {
        x.isFinite ? min(high,max(low,x)) : fallback
    }
    public mutating func setTime(_ x: Float) { time=Self.bound(x,20,1000,100) }
    public mutating func setFeedback(_ x: Float) { feedback=Self.bound(x,0,80,0) }
    public mutating func setMix(_ x: Float) { mix=Self.bound(x,0,100,22) }
    public mutating func setDamping(_ x: Float) { damping=Self.bound(x,0,100,20) }
    private enum CodingKeys: String,CodingKey { case time,feedback,mix,damping,pingPong }
    public init(from decoder: Decoder) throws {
        let c=try decoder.container(keyedBy: CodingKeys.self)
        self.init(time: try c.decode(Float.self,forKey: .time),feedback: try c.decode(Float.self,forKey: .feedback),
                  mix: try c.decode(Float.self,forKey: .mix),damping: try c.decode(Float.self,forKey: .damping),
                  pingPong: try c.decode(Bool.self,forKey: .pingPong))
    }
}

public struct EchoDelaySettings: Codable, Equatable, Sendable {
    public var enabled: Bool
    public private(set) var preset: EchoPreset
    public var parameters: EchoParameters
    public init(enabled: Bool = false,preset: EchoPreset = .slapback,parameters: EchoParameters? = nil) {
        self.enabled=enabled;self.preset=preset;self.parameters=parameters ?? preset.parameters
    }
    public var customized: Bool { parameters != preset.parameters }
    public mutating func select(_ preset: EchoPreset) { self.preset=preset;parameters=preset.parameters }
    public mutating func reset() { parameters=preset.parameters }
}
