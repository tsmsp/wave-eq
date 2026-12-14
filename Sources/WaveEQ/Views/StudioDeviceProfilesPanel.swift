import SwiftUI
import WaveEQCore

struct StudioDeviceProfilesPanel: View {
    @ObservedObject var model: WaveEQModel
    @State private var confirmOverwrite=false
    @State private var confirmDelete=false
    @State private var targetUID: String?
    var body: some View {
        VStack(alignment: .leading,spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "speaker.wave.2").foregroundStyle(StudioTheme.blue)
                VStack(alignment: .leading,spacing: 3) {
                    Text(model.outputName).font(.caption.weight(.semibold)).lineLimit(2)
                    Text(model.currentOutputUID == nil ? "Device identity unavailable" : (model.currentDeviceProfile == nil ? "No saved profile" : "Saved profile available"))
                        .font(.caption2).foregroundStyle(StudioTheme.muted)
                }
                Spacer()
                StudioDisplay(value: "\(model.deviceProfiles.count) SAVED")
            }
            Toggle("Auto recall on output change",isOn: Binding(get: { model.autoDeviceProfiles },set: { model.setAutoDeviceProfiles($0) }))
                .toggleStyle(.checkbox).font(.caption)
            HStack {
                Button(model.currentDeviceProfile == nil ? "Save current" : "Update saved") {
                    if model.currentDeviceProfile == nil { model.saveDeviceProfile() }
                    else { targetUID=model.currentOutputUID;confirmOverwrite=true }
                }.disabled(model.currentOutputUID == nil)
                Button("Recall") { model.recallDeviceProfile() }.disabled(model.currentDeviceProfile == nil)
                Spacer()
                Button(role: .destructive) { targetUID=model.currentOutputUID;confirmDelete=true } label: {
                    Image(systemName: "trash")
                }.disabled(model.currentDeviceProfile == nil).help("Delete saved profile for this output")
            }.controlSize(.small)
            if !model.deviceProfiles.isEmpty {
                VStack(alignment: .leading,spacing: 4) {
                    ForEach(model.deviceProfiles.values.sorted { a,b in
                        a.name == b.name ? a.id < b.id : a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
                    }) { profile in
                        HStack {
                            Image(systemName: profile.id == model.currentOutputUID ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(profile.id == model.currentOutputUID ? StudioTheme.blue : StudioTheme.muted)
                            Text(profile.name).lineLimit(1)
                            Spacer()
                            Text(profile.settings.mode).foregroundStyle(StudioTheme.muted)
                        }.font(.caption2)
                    }
                }.padding(7).background(StudioTheme.recess,in: RoundedRectangle(cornerRadius: 4))
            }
            Text("Saves both EQ banks, balance, stereo, compressor and exciter. Master, mixer and limiter stay global. Booster resets and makeup is zero on recall.")
                .font(.caption2).foregroundStyle(StudioTheme.muted)
            Text("Auto recall uses neutral sound for unsaved devices once a profile exists. Edits are saved only when you choose Save or Update.")
                .font(.caption2).foregroundStyle(StudioTheme.muted)
        }
        .confirmationDialog("Replace the saved device profile?",isPresented: $confirmOverwrite) {
            Button("Update saved profile") {
                if let targetUID,targetUID == model.currentOutputUID { model.saveDeviceProfile() }
            }
        }
        .confirmationDialog("Delete the saved device profile?",isPresented: $confirmDelete) {
            Button("Delete profile",role: .destructive) {
                if let targetUID,targetUID == model.currentOutputUID { model.deleteDeviceProfile() }
            }
        }
    }
}
