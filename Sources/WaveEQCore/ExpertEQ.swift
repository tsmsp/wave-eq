import Foundation

public enum ExpertFilterType: String, Codable, CaseIterable, Identifiable, Sendable {
    case bell = "Bell", lowShelf = "Low Shelf", highShelf = "High Shelf"
    case highPass = "High Pass", lowPass = "Low Pass", notch = "Notch"
    public var id: String { rawValue }
    public var usesGain: Bool { self == .bell || self == .lowShelf || self == .highShelf }
    public var usesQ: Bool { self != .lowShelf && self != .highShelf }
}

public struct ExpertBand: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var type: ExpertFilterType
    public private(set) var frequency: Double
    public private(set) var gain: Double
    public private(set) var q: Double
    public init(enabled: Bool = true, type: ExpertFilterType = .bell, frequency: Double = 1000, gain: Double = 0, q: Double = 1.41421356) {
        self.enabled = enabled
        self.type = type
        self.frequency = Self.bound(frequency,20,20000,1000)
        self.gain = Self.bound(gain,-12,12,0)
        self.q = Self.bound(q,0.2,10,1.41421356)
    }
    private static func bound(_ x: Double,_ low: Double,_ high: Double,_ fallback: Double) -> Double {
        x.isFinite ? min(high,max(low,x)) : fallback
    }
    public mutating func setFrequency(_ x: Double) { frequency = Self.bound(x,20,20000,1000) }
    public mutating func setGain(_ x: Double) { gain = Self.bound(x,-12,12,0) }
    public mutating func setQ(_ x: Double) { q = Self.bound(x,0.2,10,1.41421356) }
    private enum CodingKeys: String,CodingKey { case enabled,type,frequency,gain,q }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(enabled: try c.decode(Bool.self,forKey: .enabled),type: try c.decode(ExpertFilterType.self,forKey: .type),
                  frequency: try c.decode(Double.self,forKey: .frequency),gain: try c.decode(Double.self,forKey: .gain),
                  q: try c.decode(Double.self,forKey: .q))
    }
}

public struct ExpertBiquad: Equatable, Sendable {
    public let b0: Double, b1: Double, b2: Double, a1: Double, a2: Double
    public static let identity = ExpertBiquad(b0: 1,b1: 0,b2: 0,a1: 0,a2: 0)
    public var values: [Double] { [b0,b1,b2,a1,a2] }
    public var stable: Bool {
        values.allSatisfy { $0.isFinite } && abs(a2)<1 && 1+a1+a2>0 && 1-a1+a2>0
    }
    public func magnitudeSquared(cosine c: Double,sine s: Double) -> Double {
        let nr = (b0+b2)*c+b1, ni = (b0-b2)*s
        let dr = (1+a2)*c+a1, di = (1-a2)*s
        return (nr*nr+ni*ni)/max(1e-30,dr*dr+di*di)
    }
}

public enum ExpertEQ {
    public static let bandCount = 6
    public static var flat: [ExpertBand] { [60,150,500,1500,5000,12000].map { ExpertBand(frequency: $0) } }
    public static func supported(_ band: ExpertBand,sampleRate: Double) -> Bool {
        sampleRate.isFinite && sampleRate >= 8000 && sampleRate <= 384000 && band.frequency < sampleRate*0.45
    }
    public static func coefficients(_ band: ExpertBand,sampleRate: Double,shelfUsesQ: Bool = false) -> ExpertBiquad {
        guard band.enabled,supported(band,sampleRate: sampleRate) else { return .identity }
        if band.type.usesGain && abs(band.gain)<0.001 { return .identity }
        let w = 2*Double.pi*band.frequency/sampleRate
        let c = cos(w), s = sin(w), a = pow(10,band.gain/40), alpha = s/(2*band.q)
        var b0 = 1.0, b1 = 0.0, b2 = 0.0, a0 = 1.0, a1 = 0.0, a2 = 0.0
        switch band.type {
        case .bell:
            b0=1+alpha*a; b1 = -2*c; b2=1-alpha*a
            a0=1+alpha/a; a1=b1; a2=1-alpha/a
        case .lowPass:
            b0=(1-c)/2; b1=1-c; b2=b0
            a0=1+alpha; a1 = -2*c; a2=1-alpha
        case .highPass:
            b0=(1+c)/2; b1 = -(1+c); b2=b0
            a0=1+alpha; a1 = -2*c; a2=1-alpha
        case .notch:
            b0=1; b1 = -2*c; b2=1
            a0=1+alpha; a1=b1; a2=1-alpha
        case .lowShelf:
            // RBJ shelf slope S = 1; Q is not a shelf parameter.
            let beta = shelfUsesQ ? 2*sqrt(a)*alpha : sqrt(2*a)*s
            b0=a*((a+1)-(a-1)*c+beta); b1=2*a*((a-1)-(a+1)*c); b2=a*((a+1)-(a-1)*c-beta)
            a0=(a+1)+(a-1)*c+beta; a1 = -2*((a-1)+(a+1)*c); a2=(a+1)+(a-1)*c-beta
        case .highShelf:
            let beta = shelfUsesQ ? 2*sqrt(a)*alpha : sqrt(2*a)*s
            b0=a*((a+1)+(a-1)*c+beta); b1 = -2*a*((a-1)+(a+1)*c); b2=a*((a+1)+(a-1)*c-beta)
            a0=(a+1)-(a-1)*c+beta; a1=2*((a-1)-(a+1)*c); a2=(a+1)-(a-1)*c-beta
        }
        let result = ExpertBiquad(b0: b0/a0,b1: b1/a0,b2: b2/a0,a1: a1/a0,a2: a2/a0)
        return result.stable ? result : .identity
    }
    public static func responseDB(_ filters: [ExpertBiquad],frequency: Double,sampleRate: Double) -> Double {
        guard sampleRate.isFinite,sampleRate>0,frequency.isFinite else { return 0 }
        let w = 2*Double.pi*min(sampleRate/2,max(0,frequency))/sampleRate
        let c = cos(w), s = sin(w)
        return filters.reduce(0) { $0+10*log10(max(1e-30,$1.magnitudeSquared(cosine: c,sine: s))) }
    }
    public static func estimatedPeakDB(_ bands: [ExpertBand],sampleRate: Double) -> Float {
        guard sampleRate.isFinite,sampleRate>=8000,sampleRate<=384000 else { return 0 }
        let filters = bands.map { coefficients($0,sampleRate: sampleRate) }.filter { $0 != .identity }
        guard !filters.isEmpty else { return 0 }
        let high = sampleRate/2
        var peak = max(0,responseDB(filters,frequency: 0,sampleRate: sampleRate))
        let span = log(high)
        for i in 0...2048 {
            peak=max(peak,responseDB(filters,frequency: exp(span*Double(i)/2048),sampleRate: sampleRate))
        }
        for band in bands {
            peak=max(peak,responseDB(filters,frequency: band.frequency,sampleRate: sampleRate))
        }
        return peak > 0.0001 ? Float(peak+0.5) : 0
    }
}
