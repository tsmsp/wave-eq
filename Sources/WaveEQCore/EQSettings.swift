import Foundation

public struct EQSettings: Codable, Equatable, Sendable {
    public static let frequencies: [Float] = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    public private(set) var gains: [Float]
    public private(set) var preamp: Float
    public var enabled: Bool
    public private(set) var expertBands: [ExpertBand]?

    public init(gains: [Float] = Array(repeating: 0, count: 10), preamp: Float = 0, enabled: Bool = true, expertBands: [ExpertBand]? = nil) {
        self.gains = gains.count == Self.frequencies.count ? gains.map(Self.clamp) : Array(repeating: 0, count: 10)
        self.preamp = Self.clamp(preamp)
        self.enabled = enabled
        self.expertBands = expertBands.map { $0.count == ExpertEQ.bandCount ? $0 : ExpertEQ.flat }
    }

    private static func clamp(_ value: Float) -> Float {
        value.isFinite ? min(12, max(-12, value)) : 0
    }

    public mutating func setGain(_ value: Float, at index: Int) {
        guard gains.indices.contains(index) else { return }
        gains[index] = Self.clamp(value)
    }

    public mutating func setExpertBand(_ band: ExpertBand, at index: Int) {
        guard expertBands?.indices.contains(index) == true else { return }
        expertBands?[index] = band
    }

    public mutating func setPreamp(_ value: Float) {
        preamp = Self.clamp(value)
    }

    // Reference estimate at 48 kHz; live routing uses its actual sample rate.
    public var inputAttenuationDB: Float {
        SmartGain.attenuationDB(settings: self,sampleRate: 48000)
    }

    public var inputScalar: Float {
        pow(10, inputAttenuationDB / 20)
    }

    private enum CodingKeys: String, CodingKey { case gains, preamp, enabled, expertBands }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(gains: try c.decode([Float].self, forKey: .gains),
                  preamp: try c.decode(Float.self, forKey: .preamp),
                  enabled: try c.decode(Bool.self, forKey: .enabled),
                  expertBands: try c.decodeIfPresent([ExpertBand].self,forKey: .expertBands))
    }
}

public enum EQPreset: String, CaseIterable, Identifiable, Sendable {
    case flat = "Flat", bass = "Bass Boost", rock = "Rock", jazz = "Jazz", vocal = "Vocal"
    case bassReduction = "Bass Reduction", treble = "Treble Boost", acoustic = "Acoustic", electronic = "Electronic", classical = "Classical", pop = "Pop", cinema = "Cinema", podcast = "Podcast"
    public var id: String { rawValue }
    public var gains: [Float] {
        switch self {
        case .flat: return Array(repeating: 0, count: 10)
        case .bass: return [6, 5, 3, 1, 0, 0, 0, 0, 0, 0]
        case .rock: return [4, 3, 2, -1, -2, 0, 2, 3, 3, 2]
        case .jazz: return [3, 2, 1, 0, -1, 0, 1, 2, 3, 3]
        case .vocal: return [-3, -2, -1, 0, 1, 3, 4, 2, 0, -1]
        case .bassReduction: return [-6,-5,-3,-1,0,0,0,0,0,0]
        case .treble: return [0,0,0,0,0,0,1,2,4,5]
        case .acoustic: return [3,2,1,1,0,1,2,3,2,1]
        case .electronic: return [5,4,2,0,-2,0,1,3,4,3]
        case .classical: return [3,2,1,0,0,0,0,1,2,3]
        case .pop: return [-1,1,2,3,3,1,0,-1,-1,0]
        case .cinema: return [5,4,2,0,-1,1,3,2,1,0]
        case .podcast: return [-6,-4,-2,0,1,2,3,2,0,-2]
        }
    }
}
