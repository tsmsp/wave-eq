import Foundation

public struct AudioMeter: Equatable, Sendable {
    public static let bandCount = 16
    public let peak: Float
    public let rms: Float
    public let bands: [Float]
    public let gainReductionDB: Float
    public let compressorReductionDB: Float
    public init(peak: Float = 0, rms: Float = 0, bands: [Float] = [], gainReductionDB: Float = 0, compressorReductionDB: Float = 0) {
        self.peak = Self.safe(peak)
        self.rms = Self.safe(rms)
        self.gainReductionDB = Self.safe(gainReductionDB)
        self.compressorReductionDB = Self.safe(compressorReductionDB)
        self.bands = (0..<Self.bandCount).map { $0 < bands.count ? Self.safe(bands[$0]) : 0 }
    }
    private static func safe(_ value: Float) -> Float { value.isFinite ? max(0,value) : 0 }
    public static func db(_ amplitude: Float) -> Float {
        max(-60,20*log10(max(0.001,safe(amplitude))))
    }
    public static func normalized(_ amplitude: Float) -> Double {
        Double(min(1,max(0,(db(amplitude)+60)/60)))
    }
    // Maximum of measured channels, not a measurement of the final HAL mix.
    public static func envelope(_ meters: [AudioMeter]) -> AudioMeter {
        AudioMeter(peak: meters.map(\.peak).max() ?? 0,
                   rms: meters.map(\.rms).max() ?? 0,
                   bands: (0..<bandCount).map { i in meters.map { $0.bands[i] }.max() ?? 0 },
                   gainReductionDB: meters.map(\.gainReductionDB).max() ?? 0,
                   compressorReductionDB: meters.map(\.compressorReductionDB).max() ?? 0)
    }
}
