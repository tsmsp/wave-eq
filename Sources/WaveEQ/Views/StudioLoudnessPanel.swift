import SwiftUI
import WaveEQCore
struct StudioLoudnessPanel: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        VStack(alignment: .leading,spacing: 8) {
            HStack {
                StudioKnob(title: "Target RMS",value: Binding(get: { Double(model.loudness.targetDB) },set: {
                    var next = model.loudness; next.setTarget(Float($0)); model.updateLoudness(next)
                }),range: -30 ... -12,reset: -20,step: 1,format: { String(format: "%.0f dBFS",$0) })
                VStack(alignment: .leading,spacing: 5) {
                    Text("Reduce loud passages").font(.caption.weight(.medium))
                    Text("Quiet audio is never boosted. Source-level RMS, not LUFS. Manual volume remains independent.").font(.caption2).foregroundStyle(StudioTheme.muted)
                    Button("Reset") { model.updateLoudness(LoudnessSettings(enabled: model.loudness.enabled)) }.buttonStyle(.borderless)
                }.frame(maxWidth: .infinity,alignment: .leading)
            }.disabled(!model.loudness.enabled)
            if model.effectsBypassed { Text("FX BYPASSED").font(.caption2).foregroundStyle(.orange) }
            Text("Per route · up to 18 dB attenuation · slow recovery").font(.caption2).foregroundStyle(StudioTheme.muted)
        }
    }
}
