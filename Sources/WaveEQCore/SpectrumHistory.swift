import Foundation

/// UI-only analyzer state. Contains measured band envelopes, never audio samples.
public struct SpectrumHistory: Equatable, Sendable {
    public struct Frame: Equatable, Sendable {
        public let time: Double
        public let levels: [Double]
    }
    public static let duration: Double = 6
    public static let capacity = 60
    public private(set) var levels = Array(repeating: 0.0,count: AudioMeter.bandCount)
    public private(set) var peaks = Array(repeating: 0.0,count: AudioMeter.bandCount)
    public private(set) var frames: [Frame] = []
    private var deadlines = Array(repeating: 0.0,count: AudioMeter.bandCount)
    private var lastTime: Double?
    public init() {}
    public mutating func reset() { self = Self() }
    public mutating func sample(_ bands: [Float], at time: Double) {
        guard time.isFinite else { return }
        if let lastTime, time < lastTime { reset() }
        let previous = lastTime ?? time
        // Repeated timestamps cannot advance peak decay or fill the history.
        if lastTime == time { return }
        for i in levels.indices {
            let value = i < bands.count ? AudioMeter.normalized(bands[i]) : 0
            levels[i] = value
            if value >= peaks[i] {
                peaks[i] = value
                deadlines[i] = time + 0.75
            } else {
                let decay = max(0,time - max(previous,deadlines[i])) * 0.4
                peaks[i] = max(value,peaks[i]-decay)
            }
        }
        lastTime = time
        frames.append(Frame(time: time,levels: levels))
        frames.removeAll { time-$0.time >= Self.duration }
        if frames.count > Self.capacity { frames.removeFirst(frames.count-Self.capacity) }
    }
}
