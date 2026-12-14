import SwiftUI
import WaveEQCore

struct StudioHeadphoneCorrectionPanel: View {
    @ObservedObject var model: WaveEQModel
    @State private var showImport=false
    @State private var showDelete=false
    @State private var targetUID: String?
    @State private var name=""
    @State private var source=""
    @State private var error=""
    var body: some View {
        VStack(alignment: .leading,spacing: 8) {
            Text(model.outputName).font(.caption.weight(.semibold))
            if let profile=model.currentCorrection {
                HStack {
                    Toggle("Enable correction",isOn: Binding(get: { model.currentCorrection?.enabled ?? false },set: { model.setCorrectionEnabled($0) }))
                        .toggleStyle(.switch).controlSize(.small)
                    Spacer()
                    StudioDisplay(value: profile.enabled ? "ON" : "BYPASS")
                }
                Text(profile.name).font(.caption.weight(.medium))
                let unsupported=profile.bands.filter { !ExpertEQ.supported($0,sampleRate: model.outputSampleRate) }.count
                Text("\(profile.bands.count) filters · preamp \(String(format: "%.1f",profile.preamp)) dB")
                    .font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.muted)
                if profile.enabled {
                    Text(String(format: "Correction attenuation %.1f dB",profile.attenuationDB(sampleRate: model.outputSampleRate)))
                        .font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.muted)
                }
                if unsupported>0 {
                    Text("\(unsupported) filter(s) bypassed at this sample rate.").font(.caption2).foregroundStyle(StudioTheme.warning)
                }
            } else {
                Text("No correction assigned to this output.").font(.caption).foregroundStyle(StudioTheme.muted)
            }
            HStack {
                Button(model.currentCorrection == nil ? "Import profile" : "Replace profile") {
                    targetUID=model.currentOutputUID
                    name=model.currentCorrection?.name ?? ""
                    source=model.currentCorrection?.source ?? ""
                    error=""
                    showImport=true
                }.disabled(model.currentOutputUID == nil)
                Link("AutoEq",destination: URL(string: "https://autoeq.app")!)
                    .font(.caption)
                Spacer()
                Button(role: .destructive) { targetUID=model.currentOutputUID;showDelete=true } label: {
                    Image(systemName: "trash")
                }.disabled(model.currentCorrection == nil).help("Delete this device's correction")
            }.controlSize(.small)
            Text("Import a matching measured-model parametric profile. Correction is separate from EQ and recalls only for this output UID. New imports start disabled.")
                .font(.caption2).foregroundStyle(StudioTheme.muted)
        }
        .sheet(isPresented: $showImport) {
            VStack(alignment: .leading,spacing: 10) {
                Text("Import headphone correction").font(.headline)
                Text("Paste AutoEq-style parametric text (PK, LSC/HSC or LS/HS with Q; max 10 enabled filters). Import replaces the current correction, disabled.")
                    .font(.caption)
                TextField("Headphone model / measurement",text: $name).textFieldStyle(.roundedBorder)
                TextEditor(text: $source).font(.system(.body,design: .monospaced))
                    .frame(minHeight: 180).border(StudioTheme.edge)
                if !error.isEmpty { Text(error).font(.caption).foregroundStyle(StudioTheme.warning) }
                HStack {
                    Spacer()
                    Button("Cancel") { showImport=false }.keyboardShortcut(.cancelAction)
                    Button("Import") {
                        do {
                            guard let targetUID else { throw CorrectionImportError.invalid("Output unavailable.") }
                            try model.importCorrection(name: name,source: source,uid: targetUID)
                            showImport=false
                        } catch let failure { error=failure.localizedDescription }
                    }.keyboardShortcut(.defaultAction)
                }
            }.padding(20).frame(width: 390)
        }
        .confirmationDialog("Delete correction for this output?",isPresented: $showDelete) {
            Button("Delete correction",role: .destructive) {
                if let targetUID { model.deleteCorrection(uid: targetUID) }
            }
        }
    }
}
