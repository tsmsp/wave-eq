import SwiftUI
import WaveEQCore

struct StudioDeviceProfilesPanel: View {
    @ObservedObject var model: WaveEQModel
    @State private var confirmOverwrite = false
    @State private var confirmDelete = false
    @State private var targetUID: String?
    var body: some View {
        VStack(alignment: .leading, spacing: Console.Space.md) {
            HStack(spacing: Console.Space.md) {
                Image(systemName: "hifispeaker").font(.system(size: 15)).foregroundStyle(Console.Palette.inkMuted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.outputName).font(Console.Typeface.bodyStrong).foregroundStyle(Console.Palette.ink).lineLimit(2)
                    Text(model.currentOutputUID == nil ? "Device identity unavailable" : (model.currentDeviceProfile == nil ? "No saved profile" : "Saved profile available"))
                        .font(Console.Typeface.caption).foregroundStyle(Console.Palette.inkMuted)
                }
                Spacer()
                Readout("\(model.deviceProfiles.count) saved", size: .small, minWidth: 60)
            }
            Toggle("Auto recall on output change", isOn: Binding(get: { model.autoDeviceProfiles }, set: { model.setAutoDeviceProfiles($0) }))
                .toggleStyle(.lampKey)
            HStack(spacing: Console.Space.sm) {
                Button(model.currentDeviceProfile == nil ? "Save current" : "Update saved") {
                    if model.currentDeviceProfile == nil { model.saveDeviceProfile() }
                    else { targetUID = model.currentOutputUID; confirmOverwrite = true }
                }
                .buttonStyle(.console).disabled(model.currentOutputUID == nil)
                Button("Recall") { model.recallDeviceProfile() }
                    .buttonStyle(.console).disabled(model.currentDeviceProfile == nil)
                Spacer()
                Button { targetUID = model.currentOutputUID; confirmDelete = true } label: { Image(systemName: "trash") }
                    .buttonStyle(.consoleDestructive)
                    .disabled(model.currentDeviceProfile == nil).help("Delete saved profile for this output")
                    .accessibilityLabel("Delete saved profile for this output")
            }
            if !model.deviceProfiles.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(model.deviceProfiles.values.sorted { a, b in
                        a.name == b.name ? a.id < b.id : a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
                    }) { profile in
                        let current = profile.id == model.currentOutputUID
                        HStack(spacing: Console.Space.md) {
                            Lamp(lit: current, size: 5)
                            Text(profile.name).font(Console.Typeface.readoutSmall)
                                .foregroundStyle(current ? Console.Palette.amber : Console.Palette.ink).lineLimit(1)
                            Spacer()
                            Legend(profile.settings.mode, small: true)
                        }
                        .padding(.horizontal, Console.Space.md).frame(height: 24)
                    }
                }
                .padding(.vertical, Console.Space.xs)
                .well()
            }
            Note("Saves both EQ banks, balance, stereo, compressor and exciter. Master, mixer and limiter stay global. The booster resets and makeup is zero on recall.")
            Note("Auto recall uses a neutral sound for unsaved devices once a profile exists. Edits are saved only when you choose Save or Update.")
        }
        .confirmationDialog("Replace the saved device profile?", isPresented: $confirmOverwrite) {
            Button("Update saved profile") {
                if let targetUID, targetUID == model.currentOutputUID { model.saveDeviceProfile() }
            }
        }
        .confirmationDialog("Delete the saved device profile?", isPresented: $confirmDelete) {
            Button("Delete profile", role: .destructive) {
                if let targetUID, targetUID == model.currentOutputUID { model.deleteDeviceProfile() }
            }
        }
    }
}
