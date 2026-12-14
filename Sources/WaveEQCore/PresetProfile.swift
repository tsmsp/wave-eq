import Foundation

public struct PresetProfile: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let settings: EQSettings

    public init(id: UUID = UUID(), name: String, settings: EQSettings) {
        self.id = id
        self.name = name
        self.settings = settings
    }
    public var selectionID: String { "user:" + id.uuidString }
    public func matches(_ current: EQSettings) -> Bool {
        settings.gains == current.gains && settings.preamp == current.preamp && settings.expertBands == current.expertBands
    }
}

public enum PresetSelection {
    public static let custom = "custom"
    public static func builtinID(_ preset: EQPreset) -> String { "builtin:" + preset.rawValue }
    public static func resolve(_ preferred: String?, settings: EQSettings, profiles: [PresetProfile]) -> String {
        if preferred == custom { return custom }
        if let preferred {
            if profiles.contains(where: { $0.selectionID == preferred && $0.matches(settings) }) { return preferred }
            if settings.expertBands == nil, EQPreset.allCases.contains(where: { builtinID($0) == preferred && $0.gains == settings.gains && settings.preamp == 0 }) { return preferred }
        }
        if settings.expertBands == nil, let preset = EQPreset.allCases.first(where: { $0.gains == settings.gains && settings.preamp == 0 }) {
            return builtinID(preset)
        }
        return custom
    }
}

/// Basic mode edits groups of the existing graphic EQ bands; it is not a separate filter engine.
public enum ToneGroup: String, CaseIterable, Identifiable, Sendable {
    case bass = "Bass", mids = "Mids", treble = "Treble"
    public var id: String { rawValue }
    public var indices: Range<Int> {
        switch self {
        case .bass: return 0..<4
        case .mids: return 4..<7
        case .treble: return 7..<10
        }
    }
    public func value(in settings: EQSettings) -> Float {
        indices.reduce(0) { $0 + settings.gains[$1] } / Float(indices.count)
    }
    public func applying(_ gain: Float, to settings: EQSettings) -> EQSettings {
        var next = settings
        for index in indices { next.setGain(gain, at: index) }
        return next
    }
}
