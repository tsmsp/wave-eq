import AVFoundation
import Foundation
import WaveEQCore

/// Local file playback only. Does not capture other apps or alter system routing.
@MainActor
final class FilePreviewEngine {
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var equalizer: AVAudioUnitEQ?
    private var file: AVAudioFile?
    private var generation = UUID()
    private var sampleRate: Double = 0

    func play(url: URL, settings: EQSettings, onFinish: @escaping @MainActor () -> Void) throws {
        stop()
        let nextFile = try AVAudioFile(forReading: url)
        let nextEngine = AVAudioEngine()
        let nextPlayer = AVAudioPlayerNode()
        let nextEQ = AVAudioUnitEQ(numberOfBands: EQSettings.frequencies.count)
        nextEngine.attach(nextPlayer)
        nextEngine.attach(nextEQ)
        let format = nextFile.processingFormat
        nextEngine.connect(nextPlayer, to: nextEQ, format: format)
        nextEngine.connect(nextEQ, to: nextEngine.mainMixerNode, format: format)
        nextEngine.mainMixerNode.outputVolume = 0.5

        engine = nextEngine
        player = nextPlayer
        equalizer = nextEQ
        file = nextFile
        sampleRate = format.sampleRate
        apply(settings)
        let token = generation
        nextPlayer.scheduleFile(nextFile, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.generation == token else { return }
                self.stop()
                onFinish()
            }
        }
        do {
            try nextEngine.start()
            nextPlayer.play()
        } catch {
            stop()
            throw error
        }
    }

    func apply(_ settings: EQSettings) {
        guard let equalizer, let player else { return }
        // Apply attenuation before boosting. Changes run on the main actor, not an audio callback.
        player.volume = settings.inputScalar
        equalizer.globalGain = settings.enabled ? settings.preamp : 0
        for (index, band) in equalizer.bands.enumerated() {
            let frequency = EQSettings.frequencies[index]
            band.filterType = .parametric
            band.frequency = min(frequency, Float(sampleRate * 0.45))
            band.bandwidth = 1
            band.gain = settings.enabled ? settings.gains[index] : 0
            band.bypass = !settings.enabled || Double(frequency) >= sampleRate * 0.45
        }
        equalizer.bypass = !settings.enabled
    }

    func stop() {
        generation = UUID()
        player?.stop()
        engine?.stop()
        player = nil
        equalizer = nil
        engine = nil
        file = nil
        sampleRate = 0
    }
}
