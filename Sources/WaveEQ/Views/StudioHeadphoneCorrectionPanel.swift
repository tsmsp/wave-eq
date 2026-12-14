import SwiftUI
import WaveEQCore

struct StudioHeadphoneCorrectionPanel: View {
    @ObservedObject var model: WaveEQModel
    @State private var showImport = false
    @State private var showDelete = false
    @State private var targetUID: String?
    @State private var name = ""
    @State private var source = ""
    @State private var error = ""
    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(spacing: Console.Space.md) {
                Image(systemName: "headphones").font(.system(size: 15)).foregroundStyle(Console.Palette.inkMuted)
                Text(model.outputName).font(Console.Typeface.bodyStrong).foregroundStyle(Console.Palette.ink).lineLimit(2)
                Spacer()
            }
            if let profile = model.currentCorrection {
                HStack(spacing: Console.Space.sm) {
                    Toggle("Correction", isOn: Binding(get: { model.currentCorrection?.enabled ?? false }, set: { model.setCorrectionEnabled($0) }))
                        .toggleStyle(.lampKey)
                        .accessibilityLabel("Enable correction")
                    Spacer()
                    Readout(profile.enabled ? (model.effectsBypassed ? "BYP" : "ON") : "OFF", size: .small,
                            tone: profile.enabled && model.effectsBypassed ? .red : .amber, minWidth: 34)
                        .disabled(!profile.enabled)
                }
                VStack(alignment: .leading, spacing: Console.Space.xs) {
                    Text(profile.name).font(Console.Typeface.readout).foregroundStyle(Console.Palette.amber).lineLimit(2)
                    let unsupported = profile.bands.filter { !ExpertEQ.supported($0, sampleRate: model.outputSampleRate) }.count
                    HStack(spacing: Console.Space.lg) {
                        Text("\(profile.bands.count) filters")
                        Text(String(format: "Preamp %.1f dB", profile.preamp))
                        if profile.enabled {
                            Text(String(format: "Attenuation %.1f dB", profile.attenuationDB(sampleRate: model.outputSampleRate)))
                        }
                    }
                    .font(Console.Typeface.readoutSmall).foregroundStyle(Console.Palette.inkMuted)
                    if unsupported > 0 {
                        Note("\(unsupported) filter(s) bypassed at this sample rate.", tone: .warning)
                    }
                }
                .padding(Console.Space.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .well(glass: true)
            } else {
                Text("No correction assigned to this output.")
                    .font(Console.Typeface.body).foregroundStyle(Console.Palette.inkMuted)
                    .frame(maxWidth: .infinity, minHeight: 48).well()
            }
            HStack(spacing: Console.Space.sm) {
                Button(model.currentCorrection == nil ? "Import profile…" : "Replace profile…") {
                    targetUID = model.currentOutputUID
                    name = model.currentCorrection?.name ?? ""
                    source = model.currentCorrection?.source ?? ""
                    error = ""
                    showImport = true
                }
                .buttonStyle(.console).disabled(model.currentOutputUID == nil)
                Link("Find profiles on AutoEq", destination: URL(string: "https://autoeq.app")!)
                    .font(Console.Typeface.caption).foregroundStyle(Console.Palette.amber)
                Spacer()
                Button { targetUID = model.currentOutputUID; showDelete = true } label: { Image(systemName: "trash") }
                    .buttonStyle(.consoleDestructive)
                    .disabled(model.currentCorrection == nil).help("Delete this device's correction")
                    .accessibilityLabel("Delete this device's correction")
            }
            Note("Import a parametric profile measured for this model. Correction is separate from EQ and recalls only for this output. New imports start disabled.")
        }
        .sheet(isPresented: $showImport) {
            ConsoleSheet(title: "Import headphone correction", width: 420) {
                Note("Paste AutoEq-style parametric text (PK, LSC/HSC or LS/HS with Q; up to 10 enabled filters). Importing replaces the current correction and leaves it disabled.")
                TextField("Headphone model / measurement", text: $name).textFieldStyle(.roundedBorder)
                TextEditor(text: $source)
                    .font(.system(size: 11, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(Console.Space.xs)
                    .frame(minHeight: 180)
                    .well()
                if !error.isEmpty { Note(error, tone: .warning) }
            } actions: {
                Button("Cancel") { showImport = false }.keyboardShortcut(.cancelAction).buttonStyle(.console)
                Button("Import") {
                    do {
                        guard let targetUID else { throw CorrectionImportError.invalid("Output unavailable.") }
                        try model.importCorrection(name: name, source: source, uid: targetUID)
                        showImport = false
                    } catch let failure { error = failure.localizedDescription }
                }
                .keyboardShortcut(.defaultAction).buttonStyle(.console)
            }
        }
        .confirmationDialog("Delete correction for this output?", isPresented: $showDelete) {
            Button("Delete correction", role: .destructive) {
                if let targetUID { model.deleteCorrection(uid: targetUID) }
            }
        }
    }
}
