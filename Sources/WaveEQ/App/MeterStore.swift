import SwiftUI
import WaveEQCore

@MainActor
final class MeterStore: ObservableObject {
    @Published private(set) var channels: [String: AudioMeter] = [:]
    private(set) var overview = AudioMeter()
    func update(_ next: [String: AudioMeter]) {
        guard channels != next else { return }
        overview = AudioMeter.envelope(Array(next.values))
        channels = next
    }
}
