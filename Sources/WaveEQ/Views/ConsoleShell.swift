import AppKit
import SwiftUI
import WaveEQCore

// MARK: - Transport bar

/// Top rail: identity, system power, output routing, clock, A/B and FX bypass.
struct TransportBar: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        HStack(spacing: Console.Space.lg) {
            wordmark
            Groove().frame(height: 28)
            HStack(spacing: Console.Space.sm) {
                Toggle("System audio", isOn: Binding(get: { model.isActive }, set: { if $0 { model.start() } else { model.stop() } }))
                    .toggleStyle(PowerToggleStyle(diameter: 24))
                    .accessibilityLabel("System audio")
                VStack(alignment: .leading, spacing: 1) {
                    Legend("System audio", small: true)
                    Text(model.isActive ? "Processing" : "Off")
                        .font(Console.Typeface.key)
                        .foregroundStyle(model.isActive ? Console.Palette.amber : Console.Palette.inkFaint)
                }
                .frame(width: 74, alignment: .leading)
            }
            HStack(spacing: Console.Space.sm) {
                Legend("Out", small: true)
                DisplayMenu(title: "Output device", value: outputLabel, minWidth: 170) {
                    Picker("Output device", selection: Binding(get: { model.selectedOutputUID }, set: { model.selectOutput($0) })) {
                        Text("System default (" + model.defaultOutputName + ")").tag("")
                        ForEach(model.outputDevices) { device in Text(device.name).tag(device.id) }
                    }
                    .pickerStyle(.inline).labelsHidden()
                }
                .frame(maxWidth: 260)
                Readout(String(format: "%.1f kHz", model.outputSampleRate/1000), size: .small, tone: .ink, minWidth: 58)
                    .help("Output sample rate")
            }
            .layoutPriority(-1)
            Spacer(minLength: Console.Space.md)
            ComparisonKeys(model: model)
            Groove().frame(height: 28)
            Toggle("FX Bypass", isOn: Binding(get: { model.effectsBypassed }, set: { model.setEffectsBypassed($0) }))
                .toggleStyle(LampKeyToggleStyle(hue: .red))
                .help("Bypass every effect. Mixer, balance and limiter remain active.")
        }
        .padding(.horizontal, Console.Space.lg)
        .frame(height: Console.Metrics.transportHeight)
        .background(FaceplateBackground(gradient: Console.Gradients.header))
    }

    private var outputLabel: String {
        if model.selectedOutputUID.isEmpty { return "Default (" + model.defaultOutputName + ")" }
        return model.outputDevices.first { $0.id == model.selectedOutputUID }?.name ?? model.outputName
    }

    private var wordmark: some View {
        HStack(spacing: Console.Space.sm) {
            WaveGlyph().frame(width: 22, height: 16)
            Text("WAVEEQ")
                .font(Console.Typeface.wordmark)
                .tracking(1.5)
                .foregroundStyle(Console.Palette.ink)
                .engraved()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("WaveEQ")
    }
}

/// The badge: a single damped cycle, drawn like a scope trace.
private struct WaveGlyph: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for i in 0...40 {
                let t = Double(i)/40
                let y = size.height/2 - CGFloat(sin(t*2*Double.pi*1.5)*(1-t*0.55))*size.height*0.42
                let p = CGPoint(x: CGFloat(t)*size.width, y: y)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            context.strokeGlow(path, width: 1.8)
        }
        .accessibilityHidden(true)
    }
}

/// A/B snapshot keys. An empty slot captures; a stored slot recalls.
private struct ComparisonKeys: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        HStack(spacing: Console.Space.xs) {
            Legend("Compare", small: true).padding(.trailing, 2)
            ForEach(SoundComparison.Slot.allCases, id: \.self) { slot in
                let active = model.comparison.active == slot
                let stored = model.comparison.snapshot(in: slot) != nil
                Button {
                    if !stored { model.captureComparison(slot) } else { model.selectComparison(slot) }
                } label: {
                    HStack(spacing: 5) {
                        Lamp(lit: active, size: 5)
                        Text(slot.rawValue)
                            .font(Console.Typeface.readout)
                            .foregroundStyle(active ? Console.Palette.amber : (stored ? Console.Palette.ink : Console.Palette.inkFaint))
                    }
                    .padding(.horizontal, 8)
                    .frame(height: Console.Metrics.keyHeight)
                    .background(KeyCap(pressed: active))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(active ? "Slot \(slot.rawValue) is active" : (stored ? "Switch to slot \(slot.rawValue)" : "Slot \(slot.rawValue) is empty. Click to capture the current sound."))
                .accessibilityLabel("Slot \(slot.rawValue)")
                .accessibilityValue(active ? "Active" : (stored ? "Stored" : "Empty"))
            }
            Menu {
                Button("Save current to A") { model.captureComparison(.a) }
                Button("Save current to B") { model.captureComparison(.b) }
            } label: {
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Console.Palette.ink)
                    .frame(width: 26, height: Console.Metrics.keyHeight)
                    .background(KeyCap())
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            .help("Capture the current sound into A or B")
            .accessibilityLabel("Capture")
        }
    }
}

// MARK: - Notices

struct NoticeStrip: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        if model.outputWarning != nil || model.effectsBypassed {
            VStack(alignment: .leading, spacing: Console.Space.xs) {
                if model.effectsBypassed {
                    HStack(spacing: Console.Space.sm) {
                        Lamp(lit: true, color: .red, size: 5)
                        Text("FX bypassed. Mixer, balance and limiter remain active.")
                    }
                }
                if let warning = model.outputWarning {
                    HStack(alignment: .firstTextBaseline, spacing: Console.Space.sm) {
                        Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 9))
                        Text(warning).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    }
                }
            }
            .font(Console.Typeface.caption)
            .foregroundStyle(Console.Palette.red)
            .padding(.horizontal, Console.Space.lg).padding(.vertical, Console.Space.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Console.Palette.redDim.opacity(0.25))
            .overlay(alignment: .bottom) { Groove(vertical: false) }
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

// MARK: - Navigation rail

struct NavRail: View {
    @ObservedObject var model: WaveEQModel
    @Binding var workspace: Workspace

    private func engaged(_ item: Workspace) -> Bool {
        switch item {
        case .overview: return model.isActive
        case .equalizer: return model.settings.enabled || model.enhancement.bassEnabled || model.enhancement.voiceEnabled
        case .dynamics: return model.loudness.enabled || model.compressor.enabled || model.limiter.enabled || model.boosterDB > 0
        case .effects: return model.stereo.enabled || model.exciter.enabled || model.space.enabled || model.echo.enabled
        case .mixer: return model.volumes.values.contains { $0 < 0.999 }
        case .presets: return false
        case .devices: return model.currentCorrection?.enabled ?? false
        }
    }

    var body: some View {
        VStack(spacing: Console.Space.xs) {
            ForEach(Workspace.allCases, id: \.self) { item in
                let selected = workspace == item
                Button { workspace = item } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .regular))
                            .frame(height: 18)
                        Text(item.shortTitle)
                            .font(Console.Typeface.legendSmall)
                            .tracking(0.4)
                            .lineLimit(1)
                    }
                    .foregroundStyle(selected ? Console.Palette.ink : Console.Palette.inkMuted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background {
                        if selected { WellBackground() }
                    }
                    .overlay(alignment: .leading) {
                        Capsule().fill(selected ? Console.Palette.amber : .clear)
                            .frame(width: 2.5, height: 22)
                            .shadow(color: selected ? Console.Palette.amber.opacity(0.8) : .clear, radius: 3)
                            .offset(x: -1)
                    }
                    .overlay(alignment: .topTrailing) {
                        Lamp(lit: engaged(item), size: 4).padding(6)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(item.rawValue)
                .accessibilityLabel(item.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
        }
        .padding(.horizontal, Console.Space.sm).padding(.vertical, Console.Space.md)
        .frame(width: Console.Metrics.navWidth)
        .frame(maxHeight: .infinity)
        .background(FaceplateBackground())
        .animation(Console.Motion.lamp, value: workspace)
    }
}

// MARK: - Master strip

/// Permanent master section: balance and preamp trims, the master fader
/// with peak/RMS ladders, and the mute key.
struct MasterStrip: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        VStack(spacing: Console.Space.md) {
            HStack(spacing: Console.Space.sm) {
                RackScrew()
                Text("MASTER").font(Console.Typeface.moduleTitle).tracking(Console.Typeface.titleTracking)
                    .foregroundStyle(Console.Palette.ink).engraved()
                Spacer()
                Lamp(lit: model.isActive, color: .green)
                Legend(model.isActive ? "Live" : "Off", small: true)
                RackScrew()
            }
            .frame(height: 22)
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: Console.Space.xs) {
                    ConsoleKnob(title: "Balance", value: Binding(get: { Double(model.balance) }, set: { model.setBalance(Float($0)) }),
                                range: -1...1, reset: 0, step: 0.01, bipolar: true, size: .small,
                                format: { $0 == 0 ? "C" : "\($0 < 0 ? "L" : "R")\(Int((abs($0)*100).rounded()))" })
                    HStack(spacing: 2) {
                        Button("L") { model.setBalance(-1) }.help("Left channel only")
                        Button("C") { model.setBalance(0) }.help("Center")
                        Button("R") { model.setBalance(1) }.help("Right channel only")
                    }
                    .buttonStyle(.consoleCompact)
                }
                ConsoleKnob(title: "Preamp", value: Binding(get: { Double(model.settings.preamp) }, set: { model.setPreamp(Float($0)) }),
                            range: -12...12, reset: 0, step: 1, bipolar: true, size: .small,
                            format: { String(format: "%+.0f dB", $0) })
                    .disabled(!model.settings.enabled)
                    .help("Equalizer input gain")
            }
            Groove(vertical: false)
            MasterBridge(model: model, store: model.meterStore)
            Button { model.toggleMasterMute() } label: {
                HStack(spacing: Console.Space.sm) {
                    Lamp(lit: model.master == 0, color: .red)
                    Image(systemName: model.master == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 10))
                    Text(model.master == 0 ? "Muted" : "Mute")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.console)
            .accessibilityLabel(model.master == 0 ? "Unmute master" : "Mute master")
        }
        .padding(Console.Space.md)
        .frame(width: Console.Metrics.masterWidth)
        .frame(maxHeight: .infinity)
        .background(FaceplateBackground())
    }
}

/// Fader and meter bridge. Observes the meter store on its own so level
/// updates redraw only this section.
private struct MasterBridge: View {
    @ObservedObject var model: WaveEQModel
    @ObservedObject var store: MeterStore
    var body: some View {
        let meter = model.isActive ? store.overview : nil
        VStack(spacing: Console.Space.sm) {
            HStack(alignment: .top, spacing: Console.Space.sm) {
                VStack(spacing: Console.Space.xs) {
                    Legend("Volume", small: true)
                    ConsoleFader(label: "Master volume",
                                 value: Binding(get: { Double(model.master) }, set: { model.setMaster(Float($0)) }),
                                 range: 0...1, step: 0.01, reset: 1,
                                 legends: [(1, "100"), (0.75, "75"), (0.5, "50"), (0.25, "25"), (0, "0")],
                                 capWidth: 30)
                        .frame(width: 62)
                }
                VStack(spacing: Console.Space.xs) {
                    Legend("Pk  Rms", small: true)
                    HStack(alignment: .top, spacing: 3) {
                        LEDLadder(level: meter.map { AudioMeter.normalized($0.peak) },
                                  peak: meter.map { AudioMeter.normalized($0.peak) })
                            .frame(width: 10)
                        LEDLadder(level: meter.map { AudioMeter.normalized($0.rms) })
                            .frame(width: 10)
                        MeterScale()
                    }
                    .padding(.vertical, 1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Output level")
                .accessibilityValue(meter.map { String(format: "Peak %.1f dB, RMS %.1f dB", AudioMeter.db($0.peak), AudioMeter.db($0.rms)) } ?? "No signal")
            }
            .frame(maxHeight: .infinity)
            HStack(spacing: Console.Space.xs) {
                readout("Vol", "\(Int((model.master*100).rounded()))%")
                readout("Peak", String(format: "%.1f", AudioMeter.db(meter?.peak ?? 0)))
                readout("RMS", String(format: "%.1f", AudioMeter.db(meter?.rms ?? 0)))
            }
            Note("Meters show the loudest route, not the final mix.")
        }
        .frame(minHeight: 220)
    }
    private func readout(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Legend(title, small: true)
            Readout(value, size: .small, minWidth: 0).frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Status strip

struct StatusStrip: View {
    @ObservedObject var model: WaveEQModel
    var body: some View {
        HStack(spacing: Console.Space.sm) {
            Lamp(lit: model.isActive || model.hasError, color: model.hasError ? .red : .green, size: 5)
            Text(model.message)
                .font(Console.Typeface.caption)
                .foregroundStyle(model.hasError ? Console.Palette.red : Console.Palette.inkMuted)
                .lineLimit(model.hasError ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .help(model.message)
            Spacer(minLength: Console.Space.xs)
            Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Development")
                .font(Console.Typeface.readoutSmall).foregroundStyle(Console.Palette.inkFaint).fixedSize()
        }
        .padding(.horizontal, Console.Space.lg).padding(.vertical, Console.Space.sm)
        .background(Console.Palette.rackGap)
    }
}
