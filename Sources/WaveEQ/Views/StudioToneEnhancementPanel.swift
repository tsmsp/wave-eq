import SwiftUI
import WaveEQCore

struct StudioToneEnhancementPanel: View {
    @ObservedObject var model: WaveEQModel
    let bass: Bool
    var body: some View {
        VStack(alignment: .leading,spacing: 8) {
            HStack {
                StudioKnob(title: "Amount",value: Binding(get: {
                    Double(bass ? model.enhancement.bassAmount : model.enhancement.voiceAmount)
                },set: { value in
                    var next = model.enhancement
                    if bass { next.setBass(Float(value)) } else { next.setVoice(Float(value)) }
                    model.updateEnhancement(next)
                }),range: 0...6,reset: 3,step: 0.5,format: { String(format: "%+.1f dB",$0) })
                VStack(alignment: .leading,spacing: 5) {
                    Text(bass ? "90 Hz low shelf" : "Speech presence · 2.8 kHz").font(.caption.weight(.medium))
                    Text(bass ? "Enhances low-frequency balance." : "Reduces muddiness near 300 Hz and emphasizes speech presence.").font(.caption2).foregroundStyle(StudioTheme.muted)
                    Button("Reset") {
                        var next = model.enhancement
                        if bass { next.setBass(3) } else { next.setVoice(3) }
                        model.updateEnhancement(next)
                    }.buttonStyle(.borderless)
                }.frame(maxWidth: .infinity,alignment: .leading)
            }.disabled(bass ? !model.enhancement.bassEnabled : !model.enhancement.voiceEnabled)
            if model.effectsBypassed { Text("FX BYPASSED").font(.caption2).foregroundStyle(.orange) }
            Text("Automatic headroom compensation · relative tonal boost").font(.caption2).foregroundStyle(StudioTheme.muted)
        }
    }
}
