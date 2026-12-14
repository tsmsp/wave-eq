import Foundation

public struct SoundSnapshot: Codable, Equatable, Sendable {
    public var graphic = EQSettings()
    public var expert = EQSettings(expertBands: ExpertEQ.flat)
    public var mode = "Advanced"
    public var balance: Float = 0
    public var limiter = LimiterSettings()
    public var stereo = StereoSettings()
    public var compressor = CompressorSettings()
    public var exciter = ExciterSettings()
    public var space = AcousticSpaceSettings()
    public var echo = EchoDelaySettings()
    public var enhancement = ToneEnhancement()
    public init() {}
    private enum CodingKeys: String,CodingKey { case graphic,expert,mode,balance,limiter,stereo,compressor,exciter,space,echo,enhancement }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        graphic = try c.decode(EQSettings.self,forKey: .graphic)
        expert = try c.decode(EQSettings.self,forKey: .expert)
        mode = try c.decode(String.self,forKey: .mode)
        balance = try c.decode(Float.self,forKey: .balance)
        limiter = try c.decode(LimiterSettings.self,forKey: .limiter)
        stereo = try c.decode(StereoSettings.self,forKey: .stereo)
        compressor = try c.decode(CompressorSettings.self,forKey: .compressor)
        exciter = try c.decode(ExciterSettings.self,forKey: .exciter)
        space = try c.decode(AcousticSpaceSettings.self,forKey: .space)
        echo = try c.decode(EchoDelaySettings.self,forKey: .echo)
        enhancement = try c.decodeIfPresent(ToneEnhancement.self,forKey: .enhancement) ?? ToneEnhancement()
    }
    public var valid: Bool {
        ["Basic","Advanced","Expert"].contains(mode) && graphic.expertBands == nil &&
        expert.expertBands?.count == ExpertEQ.bandCount && balance.isFinite && (-1...1).contains(balance)
    }
}
public struct SoundPreset: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var snapshot: SoundSnapshot
    public var favorite: Bool
    public init(name: String, snapshot: SoundSnapshot, favorite: Bool = false) {
        id = UUID(); self.name = name; self.snapshot = snapshot; self.favorite = favorite
    }
    public static func cleanName(_ name: String) -> String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
    }
    public func duplicate(name: String) -> SoundPreset {
        SoundPreset(name: Self.cleanName(name), snapshot: snapshot)
    }
}
public enum SoundPresetFile {
    private struct Envelope: Codable { let version: Int; let preset: SoundPreset }
    public static func encode(_ preset: SoundPreset) throws -> Data {
        try JSONEncoder().encode(Envelope(version: 2, preset: preset))
    }
    public static func decode(_ data: Data) throws -> SoundPreset {
        guard data.count <= 65536 else { throw CocoaError(.fileReadCorruptFile) }
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        let name = SoundPreset.cleanName(envelope.preset.name)
        guard [1,2].contains(envelope.version), !name.isEmpty, envelope.preset.snapshot.valid else {
            throw CocoaError(.fileReadCorruptFile)
        }
        // Reject values silently normalized by existing DSP decoders.
        let original = try JSONSerialization.jsonObject(with: data) as? NSDictionary
        var normalized = try JSONSerialization.jsonObject(with: JSONEncoder().encode(envelope)) as? [String:Any]
        if envelope.version == 1, let sourcePreset = original?["preset"] as? [String:Any],
           let sourceSnapshot = sourcePreset["snapshot"] as? [String:Any], sourceSnapshot["enhancement"] == nil,
           var preset = normalized?["preset"] as? [String:Any], var snapshot = preset["snapshot"] as? [String:Any] {
            snapshot.removeValue(forKey: "enhancement")
            preset["snapshot"] = snapshot
            normalized?["preset"] = preset
        }
        guard let normalized, original == (normalized as NSDictionary) else { throw CocoaError(.fileReadCorruptFile) }
        return SoundPreset(name: name, snapshot: envelope.preset.snapshot)
    }
}

public enum SoundPresetSelection {
    public static let custom = "custom"
    public static let defaultID = "factory:default"
    public static func factoryID(_ preset: EQPreset) -> String { "factory:" + preset.rawValue }
    public static func userID(_ preset: SoundPreset) -> String { "user:" + preset.id.uuidString }
    public static func factorySnapshot(_ preset: EQPreset) -> SoundSnapshot {
        var s = SoundSnapshot()
        s.graphic = EQSettings(gains: preset.gains)
        return s
    }
    public static func resolve(_ id: String, current: SoundSnapshot, presets: [SoundPreset]) -> String {
        if id == defaultID && current == SoundSnapshot() { return id }
        if let p = EQPreset.allCases.first(where: { factoryID($0) == id }), current == factorySnapshot(p) { return id }
        if presets.contains(where: { userID($0) == id && $0.snapshot == current }) { return id }
        return custom
    }
}
