import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WaveEQCore

struct StudioSoundPresetsPanel: View {
    @ObservedObject var model: WaveEQModel
    @State private var name = ""
    @State private var renameID: UUID?
    @State private var editing = false
    @State private var pendingDelete: UUID?
    @State private var deleting = false
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("Sound preset",selection: Binding(get: { model.selectedSoundPresetID },set: { model.selectSoundPreset($0) })) {
                    if model.selectedSoundPresetID == SoundPresetSelection.custom {
                        Text("Custom").tag(SoundPresetSelection.custom)
                    }
                    Section("Factory presets") {
                        Text("Default").tag(SoundPresetSelection.defaultID)
                        ForEach(EQPreset.allCases) { preset in
                            Text(preset.rawValue).tag(SoundPresetSelection.factoryID(preset))
                        }
                    }
                    if !model.soundPresets.isEmpty {
                        Section("My presets") {
                            ForEach(model.soundPresets) { preset in
                                Text(preset.name).tag(SoundPresetSelection.userID(preset))
                            }
                        }
                    }
                }.labelsHidden().frame(maxWidth: .infinity)
                Spacer()
                Button("Import") { importPreset() }
                Button("Save current") { name = ""; renameID = nil; editing = true }
            }
            Text("MY PRESETS").font(.caption2).foregroundStyle(StudioTheme.muted)
            if model.soundPresets.isEmpty {
                Text("Save your current sound to recall it later.").font(.caption).foregroundStyle(StudioTheme.muted)
            }
            ForEach(model.soundPresets.sorted { $0.favorite && !$1.favorite }) { preset in
                HStack {
                    Button { model.editSoundPreset(preset.id,favorite: !preset.favorite) } label: {
                        Image(systemName: preset.favorite ? "star.fill" : "star")
                    }.buttonStyle(.borderless).help("Toggle favorite")
                    Text(preset.name).lineLimit(1)
                    Spacer()
                    Button(model.selectedSoundPresetID == SoundPresetSelection.userID(preset) ? "Active" : "Apply") { model.selectSoundPreset(SoundPresetSelection.userID(preset)) }
                        .disabled(model.selectedSoundPresetID == SoundPresetSelection.userID(preset))
                    Menu {
                        Button("Update from current") { model.editSoundPreset(preset.id,capture: true) }
                        Button("Rename") { name = preset.name; renameID = preset.id; editing = true }
                        Button("Duplicate") { model.addSoundPreset(preset.duplicate(name: preset.name + " Copy")) }
                        Button("Export") { exportPreset(preset) }
                        Button("Delete",role: .destructive) { pendingDelete = preset.id; deleting = true }
                    } label: { Image(systemName: "ellipsis.circle") }.frame(width: 40)
                }
            }
            Text("Output, mixer, master and device profiles stay unchanged. Booster resets to zero.").font(.caption2).foregroundStyle(StudioTheme.muted)
            if let error { Text(error).font(.caption).foregroundStyle(.orange) }
        }
        .sheet(isPresented: $editing) {
            VStack(alignment: .leading,spacing: 12) {
                Text(renameID == nil ? "Save sound preset" : "Rename sound preset").font(.headline)
                TextField("Name",text: $name).textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Cancel") { editing = false }.keyboardShortcut(.cancelAction)
                    Button("Save") {
                        if let id = renameID { model.editSoundPreset(id,name: name) }
                        else { model.addSoundPreset(SoundPreset(name: SoundPreset.cleanName(name),snapshot: model.soundSnapshot()),select: true) }
                        editing = false
                    }.keyboardShortcut(.defaultAction).disabled(SoundPreset.cleanName(name).isEmpty)
                }
            }.padding(24).frame(width: 340)
        }
        .confirmationDialog("Delete this sound preset?",isPresented: $deleting) {
            Button("Delete",role: .destructive) { if let id = pendingDelete { model.deleteSoundPreset(id) }; pendingDelete = nil }
        }
    }
    private func importPreset() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max
            guard size <= 65536 else { throw CocoaError(.fileReadCorruptFile) }
            model.addSoundPreset(try SoundPresetFile.decode(Data(contentsOf: url)))
            error = nil
        } catch { self.error = "Import failed: " + error.localizedDescription }
    }
    private func exportPreset(_ preset: SoundPreset) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "WaveEQ-preset.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try SoundPresetFile.encode(preset).write(to: url,options: .atomic); error = nil }
        catch { self.error = "Export failed: " + error.localizedDescription }
    }
}
