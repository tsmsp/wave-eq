import Foundation

public enum CorrectionImportError: LocalizedError {
    case invalid(String)
    public var errorDescription: String? {
        switch self { case .invalid(let reason): return reason }
    }
}

/// One user-imported curve per resolved hardware UID. The original text is
/// retained and revalidated on decode; never silently clamp imported filters.
public struct HeadphoneCorrection: Codable, Equatable, Sendable {
    public let name: String
    public let source: String
    public var enabled: Bool
    public let preamp: Double
    public let bands: [ExpertBand]
    public init(name: String,source: String,enabled: Bool = false) throws {
        let cleanName=String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        guard !cleanName.isEmpty,source.utf8.count<=32768 else {
            throw CorrectionImportError.invalid("Enter a model name and a text profile under 32 KB.")
        }
        var preamp: Double?
        var bands: [ExpertBand]=[]
        var numbers=Set<Int>()
        for (index,raw) in source.components(separatedBy: .newlines).enumerated() {
            let line=raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("//") { continue }
            let t=line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            func bad()->CorrectionImportError { .invalid("Unsupported or invalid profile line \(index+1).") }
            if t.first?.lowercased()=="preamp:" {
                guard preamp==nil,t.count==3,t[2].lowercased()=="db",let value=Double(t[1]),
                      value.isFinite,(-60...0).contains(value) else { throw bad() }
                preamp=value
                continue
            }
            guard t.count>=3,t[0].lowercased()=="filter",t[1].hasSuffix(":"),
                  let number=Int(t[1].dropLast()),number>0,numbers.insert(number).inserted else { throw bad() }
            if t[2].uppercased()=="OFF" && t.count==3 { continue }
            guard t.count==12,["ON","OFF"].contains(t[2].uppercased()),
                  t[4].lowercased()=="fc",t[6].lowercased()=="hz",
                  t[7].lowercased()=="gain",t[9].lowercased()=="db",t[10].uppercased()=="Q",
                  let frequency=Double(t[5]),frequency.isFinite,(20...20000).contains(frequency),
                  let gain=Double(t[8]),gain.isFinite,(-12...12).contains(gain),
                  let q=Double(t[11]),q.isFinite,(0.2...10).contains(q) else { throw bad() }
            let type: ExpertFilterType
            switch t[3].uppercased() {
            case "PK": type = .bell
            case "LSC","LS": type = .lowShelf
            case "HSC","HS": type = .highShelf
            default: throw bad()
            }
            if t[2].uppercased()=="ON" {
                bands.append(ExpertBand(type: type,frequency: frequency,gain: gain,q: q))
                guard bands.count<=10 else { throw CorrectionImportError.invalid("At most ten enabled filters are supported.") }
            }
        }
        guard !bands.isEmpty else { throw CorrectionImportError.invalid("No enabled parametric filters found.") }
        self.name=cleanName;self.source=source;self.enabled=enabled;self.preamp=preamp ?? 0;self.bands=bands
    }
    private enum CodingKeys: String,CodingKey { case name,source,enabled }
    public init(from decoder: Decoder) throws {
        let c=try decoder.container(keyedBy: CodingKeys.self)
        try self.init(name: c.decode(String.self,forKey: .name),source: c.decode(String.self,forKey: .source),
                      enabled: c.decode(Bool.self,forKey: .enabled))
    }
    public func filters(sampleRate: Double)->[ExpertBiquad] {
        guard enabled else { return [] }
        return bands.map { ExpertEQ.coefficients($0,sampleRate: sampleRate,shelfUsesQ: true) }
    }
    /// Extra independent attenuation: never amplify with the imported preamp.
    /// Estimate response at the actual sample rate, including shelf resonance.
    public func attenuationDB(sampleRate: Double)->Double {
        guard enabled,sampleRate.isFinite,sampleRate>=8000,sampleRate<=384000 else { return 0 }
        let coefficients=filters(sampleRate: sampleRate)
        var peak=max(0,ExpertEQ.responseDB(coefficients,frequency: 0,sampleRate: sampleRate))
        for i in 0...2048 {
            let f=exp(log(sampleRate/2)*Double(i)/2048)
            peak=max(peak,ExpertEQ.responseDB(coefficients,frequency: f,sampleRate: sampleRate))
        }
        for b in bands { peak=max(peak,ExpertEQ.responseDB(coefficients,frequency: b.frequency,sampleRate: sampleRate)) }
        return min(preamp,-(peak>0.0001 ? peak+0.5 : 0))
    }
    public func processingGain(sampleRate: Double)->Float {
        Float(pow(10,attenuationDB(sampleRate: sampleRate)/20))
    }
    public static func active(uid: String?,profiles: [String:HeadphoneCorrection])->HeadphoneCorrection? {
        guard let uid,let profile=profiles[uid],profile.enabled else { return nil }
        return profile
    }
}
