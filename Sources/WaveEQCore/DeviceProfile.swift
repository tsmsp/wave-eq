import Foundation

/// Sound character only. Output selection, volume, mixer and limiter are global.
/// Positive makeup and booster are deliberately not recalled from device profiles.
public struct DeviceProfileSettings: Codable, Equatable, Sendable {
    public let graphic: EQSettings
    public let expert: EQSettings
    public let mode: String
    public let balance: Float
    public let stereo: StereoSettings
    public let compressor: CompressorSettings
    public let exciter: ExciterSettings

    public init(graphic: EQSettings = EQSettings(),
                expert: EQSettings = EQSettings(expertBands: ExpertEQ.flat),
                mode: String = "Advanced", balance: Float = 0,
                stereo: StereoSettings = StereoSettings(),
                compressor: CompressorSettings = CompressorSettings(),
                exciter: ExciterSettings = ExciterSettings()) {
        self.graphic=EQSettings(gains: graphic.gains,preamp: graphic.preamp,enabled: graphic.enabled)
        self.expert=EQSettings(gains: expert.gains,preamp: expert.preamp,enabled: expert.enabled,
                               expertBands: expert.expertBands ?? ExpertEQ.flat)
        self.mode=["Basic","Advanced","Expert"].contains(mode) ? mode : "Advanced"
        self.balance=StereoBalance.centered(balance)
        self.stereo=stereo
        var safeCompressor=compressor
        safeCompressor.setMakeup(0)
        self.compressor=safeCompressor
        self.exciter=exciter
    }
    public var normalized: DeviceProfileSettings {
        DeviceProfileSettings(graphic: graphic,expert: expert,mode: mode,balance: balance,
                              stereo: stereo,compressor: compressor,exciter: exciter)
    }
    public var activeEQ: EQSettings { mode=="Expert" ? expert : graphic }
}

public struct DeviceProfile: Codable, Equatable, Identifiable, Sendable {
    public let id: String // stable Core Audio UID, never a transient object ID
    public let name: String
    public let settings: DeviceProfileSettings
    public init(id: String,name: String,settings: DeviceProfileSettings) {
        self.id=id
        self.name=name
        self.settings=settings.normalized
    }
}

public enum DeviceProfileRecall {
    /// No automatic writes to a saved profile. With auto recall and a nonempty
    /// bank, an unprofiled device gets a neutral sound instead of another
    /// device's correction. An unreadable UID must not trigger recall.
    public static func resolve(uid: String?,previousUID: String?,automatic: Bool,
                               profiles: [String:DeviceProfile]) -> DeviceProfileSettings? {
        guard automatic,let uid,!uid.isEmpty,uid != previousUID,!profiles.isEmpty else { return nil }
        if let profile=profiles[uid],profile.id==uid { return profile.settings.normalized }
        return DeviceProfileSettings()
    }
}
