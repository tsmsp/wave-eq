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

    private var currentName: String {
        let id = model.selectedSoundPresetID
        if id == SoundPresetSelection.defaultID { return "Default" }
        if let preset = EQPreset.allCases.first(where: { SoundPresetSelection.factoryID($0) == id }) { return preset.rawValue }
        if let preset = model.soundPresets.first(where: { SoundPresetSelection.userID($0) == id }) { return preset.name }
        return "Custom"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(spacing: Console.Space.sm) {
                Legend("Loaded")
                DisplayMenu(title: "Sound preset", value: currentName, minWidth: 200) {
                    Picker("Sound preset", selection: Binding(get: { model.selectedSoundPresetID }, set: { model.selectSoundPreset($0) })) {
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
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
                .frame(maxWidth: 360)
                Spacer()
                Button("Import…") { importPreset() }.buttonStyle(.console)
                Button("Save current…") { name = ""; renameID = nil; editing = true }.buttonStyle(.console)
            }
            Legend("My presets")
            VStack(spacing: 0) {
                if model.soundPresets.isEmpty {
                    Text("Save your current sound to recall it later.")
                        .font(Console.Typeface.body).foregroundStyle(Console.Palette.inkMuted)
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                let sorted = model.soundPresets.sorted { $0.favorite && !$1.favorite }
                ForEach(sorted) { preset in
                    let active = model.selectedSoundPresetID == SoundPresetSelection.userID(preset)
                    HStack(spacing: Console.Space.md) {
                        Button { model.editSoundPreset(preset.id, favorite: !preset.favorite) } label: {
                            Image(systemName: preset.favorite ? "star.fill" : "star")
                                .font(.system(size: 11))
                                .foregroundStyle(preset.favorite ? Console.Palette.amber : Console.Palette.inkFaint)
                        }
                        .buttonStyle(.plain).help("Toggle favorite")
                        .accessibilityLabel(preset.favorite ? "Remove favorite" : "Mark favorite")
                        Lamp(lit: active, size: 5)
                        Text(preset.name).font(Console.Typeface.readout)
                            .foregroundStyle(active ? Console.Palette.amber : Console.Palette.ink)
                            .lineLimit(1)
                        Spacer()
                        Button(active ? "Active" : "Apply") { model.selectSoundPreset(SoundPresetSelection.userID(preset)) }
                            .buttonStyle(.consoleCompact)
                            .disabled(active)
                        Menu {
                            Button("Update from current") { model.editSoundPreset(preset.id, capture: true) }
                            Button("Rename…") { name = preset.name; renameID = preset.id; editing = true }
                            Button("Duplicate") { model.addSoundPreset(preset.duplicate(name: preset.name + " Copy")) }
                            Button("Export…") { exportPreset(preset) }
                            Divider()
                            Button("Delete", role: .destructive) { pendingDelete = preset.id; deleting = true }
                        } label: {
                            Image(systemName: "ellipsis").font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Console.Palette.ink)
                                .frame(width: 26, height: 18)
                                .background(KeyCap())
                        }
                        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                        .accessibilityLabel("More actions for " + preset.name)
                    }
                    .padding(.horizontal, Console.Space.md).frame(height: 32)
                    .background(active ? Console.Palette.amber.opacity(0.06) : .clear)
                    if preset.id != sorted.last?.id { Groove(vertical: false).opacity(0.6) }
                }
            }
            .well()
            Note("Output, mixer, master and device profiles stay unchanged. The booster resets to zero.")
            if let error { Note(error, tone: .warning) }
        }
        .sheet(isPresented: $editing) {
            ConsoleSheet(title: renameID == nil ? "Save sound preset" : "Rename sound preset") {
                TextField("Name", text: $name).textFieldStyle(.roundedBorder)
            } actions: {
                Button("Cancel") { editing = false }.keyboardShortcut(.cancelAction).buttonStyle(.console)
                Button("Save") {
                    if let id = renameID { model.editSoundPreset(id, name: name) }
                    else { model.addSoundPreset(SoundPreset(name: SoundPreset.cleanName(name), snapshot: model.soundSnapshot()), select: true) }
                    editing = false
                }
                .keyboardShortcut(.defaultAction).buttonStyle(.console)
                .disabled(SoundPreset.cleanName(name).isEmpty)
            }
        }
        .confirmationDialog("Delete this sound preset?", isPresented: $deleting) {
            Button("Delete", role: .destructive) { if let id = pendingDelete { model.deleteSoundPreset(id) }; pendingDelete = nil }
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
        do { try SoundPresetFile.encode(preset).write(to: url, options: .atomic); error = nil }
        catch { self.error = "Export failed: " + error.localizedDescription }
    }
}

/// Sheet chrome shared by every dialog: faceplate, engraved title, key row.
struct ConsoleSheet<Body_: View, Actions: View>: View {
    let title: String
    var width: CGFloat = 360
    @ViewBuilder let content: () -> Body_
    @ViewBuilder let actions: () -> Actions
    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.lg) {
            Text(title.uppercased())
                .font(Console.Typeface.moduleTitle).tracking(Console.Typeface.titleTracking)
                .foregroundStyle(Console.Palette.ink).engraved()
            content()
            HStack(spacing: Console.Space.sm) {
                Spacer()
                actions()
            }
        }
        .padding(Console.Space.xxl)
        .frame(width: width)
        .background(FaceplateBackground())
        .preferredColorScheme(.dark)
    }
}
