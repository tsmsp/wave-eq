import AppKit
import SwiftUI
import WaveEQCore

enum Workspace: String, CaseIterable {
    case overview = "Overview", equalizer = "Equalizer", dynamics = "Dynamics", effects = "Effects", mixer = "Mixer", presets = "Presets", devices = "Devices"
    var icon: String {
        switch self {
        case .overview: return "gauge.with.dots.needle.33percent"
        case .equalizer: return "slider.vertical.3"
        case .dynamics: return "waveform.path.ecg"
        case .effects: return "dot.radiowaves.left.and.right"
        case .mixer: return "square.split.1x2"
        case .presets: return "square.stack.3d.up"
        case .devices: return "headphones"
        }
    }
    var shortTitle: String {
        switch self {
        case .overview: return "Monitor"
        case .equalizer: return "EQ"
        case .dynamics: return "Dynamics"
        case .effects: return "Effects"
        case .mixer: return "Mixer"
        case .presets: return "Presets"
        case .devices: return "Devices"
        }
    }
}

struct EqualizerView: View {
    @ObservedObject var model: WaveEQModel
    @AppStorage("waveeq.console.workspace.v1") private var workspace: Workspace = .overview
    @AppStorage("waveeq.console.soundPresetsExpanded") private var soundPresetsExpanded = true
    @AppStorage("waveeq.console.loudnessExpanded") private var loudnessExpanded = true
    @AppStorage("waveeq.console.bassExpanded") private var bassExpanded = true
    @AppStorage("waveeq.console.voiceExpanded") private var voiceExpanded = true
    @AppStorage("waveeq.console.mixerExpanded") private var mixerExpanded = true
    @AppStorage("waveeq.console.spectrumExpanded") private var spectrumExpanded = true
    @AppStorage("waveeq.console.eqExpanded") private var eqExpanded = true
    @AppStorage("waveeq.console.limiterExpanded") private var limiterExpanded = true
    @AppStorage("waveeq.console.boosterExpanded") private var boosterExpanded = true
    @AppStorage("waveeq.console.stereoExpanded") private var stereoExpanded = true
    @AppStorage("waveeq.console.compressorExpanded") private var compressorExpanded = true
    @AppStorage("waveeq.console.exciterExpanded") private var exciterExpanded = false
    @AppStorage("waveeq.console.deviceProfilesExpanded") private var deviceProfilesExpanded = false
    @AppStorage("waveeq.console.correctionExpanded") private var correctionExpanded = false
    @AppStorage("waveeq.console.spaceExpanded") private var spaceExpanded = true
    @AppStorage("waveeq.console.echoExpanded") private var echoExpanded = true
    @State private var expertIndex = 0
    @State private var showInactive = false

    var body: some View {
        VStack(spacing: 0) {
            TransportBar(model: model)
            Groove(vertical: false)
            NoticeStrip(model: model)
            HStack(spacing: 0) {
                NavRail(model: model, workspace: $workspace)
                Groove()
                ScrollView {
                    RackLayout {
                        workspaceContent
                    }
                    .padding(Console.Space.md)
                    .animation(Console.Motion.panel, value: workspace)
                }
                .scrollIndicators(.automatic)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Console.Palette.rackGap)
                Groove()
                MasterStrip(model: model)
            }
            Groove(vertical: false)
            StatusStrip(model: model)
        }
        .background(Console.Palette.chassis)
        .foregroundStyle(Console.Palette.ink)
        // Neutral tint keeps the system focus ring from reading as a lit amber lamp.
        .tint(Console.Palette.ink)
        .preferredColorScheme(.dark)
    }

    private var fx: Bool { model.effectsBypassed }

    @ViewBuilder private var workspaceContent: some View {
        switch workspace {
        case .overview:
            spectrumModule.rackSpan(.half)
            mixerModule.rackSpan(.half)
            equalizerModule.rackSpan(.full)
        case .equalizer:
            equalizerModule.rackSpan(.full)
            bassModule.rackSpan(.half)
            voiceModule.rackSpan(.half)
            spectrumModule.rackSpan(.full)
        case .dynamics:
            RackModule(title: "Loudness Equalization", expanded: $loudnessExpanded,
                       power: Binding(get: { model.loudness.enabled }, set: { model.setLoudnessEnabled($0) }), fxBypassed: fx) {
                StudioLoudnessPanel(model: model)
            }.rackSpan(.half)
            RackModule(title: "Volume Booster", expanded: $boosterExpanded, fxBypassed: fx) {
                BoosterPanel(model: model)
            }.rackSpan(.half)
            RackModule(title: "Dynamics Compressor", expanded: $compressorExpanded,
                       power: Binding(get: { model.compressor.enabled }, set: { model.setCompressorEnabled($0) }), fxBypassed: fx) {
                StudioCompressorPanel(model: model, store: model.meterStore)
            }.rackSpan(.half)
            RackModule(title: "Audio Limiter", expanded: $limiterExpanded,
                       power: Binding(get: { model.limiter.enabled }, set: { model.setLimiterEnabled($0) })) {
                StudioLimiterPanel(store: model.meterStore, active: model.isActive, enabled: model.limiter.enabled,
                                   ceiling: Binding(get: { Double(model.limiter.ceilingDB) }, set: { model.setLimiterCeiling(Float($0)) }))
            }.rackSpan(.half)
        case .effects:
            RackModule(title: "Stereo Enhancement", expanded: $stereoExpanded,
                       power: Binding(get: { model.stereo.enabled }, set: { model.setStereoEnabled($0) }), fxBypassed: fx) {
                StudioStereoPanel(model: model)
            }.rackSpan(.half)
            RackModule(title: "Audio Exciter", expanded: $exciterExpanded,
                       power: Binding(get: { model.exciter.enabled }, set: { model.setExciterEnabled($0) }), fxBypassed: fx) {
                StudioExciterPanel(model: model)
            }.rackSpan(.half)
            RackModule(title: "Acoustic Spaces", expanded: $spaceExpanded,
                       power: Binding(get: { model.space.enabled }, set: { model.setSpaceEnabled($0) }), fxBypassed: fx) {
                StudioAcousticSpacesPanel(model: model)
            }.rackSpan(.half)
            RackModule(title: "Echo & Delay", expanded: $echoExpanded,
                       power: Binding(get: { model.echo.enabled }, set: { model.setEchoEnabled($0) }), fxBypassed: fx) {
                StudioEchoDelayPanel(model: model)
            }.rackSpan(.half)
        case .mixer:
            mixerModule.rackSpan(.full)
        case .presets:
            RackModule(title: "Sound Presets", expanded: $soundPresetsExpanded) {
                StudioSoundPresetsPanel(model: model)
            }.rackSpan(.full)
        case .devices:
            RackModule(title: "Device Profiles", expanded: $deviceProfilesExpanded) {
                StudioDeviceProfilesPanel(model: model)
            }.rackSpan(.half)
            RackModule(title: "Headphone Correction", expanded: $correctionExpanded,
                       fxBypassed: fx && (model.currentCorrection?.enabled ?? false)) {
                StudioHeadphoneCorrectionPanel(model: model)
            }.rackSpan(.half)
        }
    }

    private var spectrumModule: some View {
        RackModule(title: "Spectrum Analyzer", expanded: $spectrumExpanded,
                   power: Binding(get: { model.spectrumEnabled }, set: { model.setSpectrumEnabled($0) })) {
            if model.spectrumEnabled {
                SpectrumDisplay(store: model.meterStore, active: model.isActive)
            } else {
                Text("Spectrum analysis is off. Press the power key to measure.")
                    .font(Console.Typeface.body).foregroundStyle(Console.Palette.inkMuted)
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
    }
    private var equalizerModule: some View {
        RackModule(title: "Equalizer", expanded: $eqExpanded,
                   power: Binding(get: { model.settings.enabled }, set: { model.setEnabled($0) }), fxBypassed: fx) {
            EqualizerPanel(model: model, expertIndex: $expertIndex)
        }
    }
    private var mixerModule: some View {
        RackModule(title: "Application Mixer", expanded: $mixerExpanded) {
            MixerPanel(model: model, showInactive: $showInactive)
        }
    }
    private var bassModule: some View {
        RackModule(title: "Bass Enhancer", expanded: $bassExpanded,
                   power: Binding(get: { model.enhancement.bassEnabled }, set: { model.setBassEnabled($0) }), fxBypassed: fx) {
            StudioToneEnhancementPanel(model: model, bass: true)
        }
    }
    private var voiceModule: some View {
        RackModule(title: "Voice Clarity", expanded: $voiceExpanded,
                   power: Binding(get: { model.enhancement.voiceEnabled }, set: { model.setVoiceEnabled($0) }), fxBypassed: fx) {
            StudioToneEnhancementPanel(model: model, bass: false)
        }
    }
}
