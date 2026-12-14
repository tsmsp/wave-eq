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
    public init() {}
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
        try JSONEncoder().encode(Envelope(version: 1, preset: preset))
    }
    public static func decode(_ data: Data) throws -> SoundPreset {
        guard data.count <= 65536 else { throw CocoaError(.fileReadCorruptFile) }
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        let name = SoundPreset.cleanName(envelope.preset.name)
        guard envelope.version == 1, !name.isEmpty, envelope.preset.snapshot.valid else {
            throw CocoaError(.fileReadCorruptFile)
        }
        // Reject values silently normalized by existing DSP decoders.
        let original = try JSONSerialization.jsonObject(with: data) as? NSDictionary
        let normalized = try JSONSerialization.jsonObject(with: JSONEncoder().encode(envelope)) as? NSDictionary
        guard original == normalized else { throw CocoaError(.fileReadCorruptFile) }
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
