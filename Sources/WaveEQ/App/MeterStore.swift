import SwiftUI
import WaveEQCore

@MainActor
final class MeterStore: ObservableObject {
    @Published private(set) var channels: [String: AudioMeter] = [:]
    func update(_ next: [String: AudioMeter]) {
        if channels != next { channels = next }
    }
    var overview: AudioMeter { AudioMeter.envelope(Array(channels.values)) }
}
