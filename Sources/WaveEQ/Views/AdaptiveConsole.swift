import AppKit
import SwiftUI
import WaveEQCore

enum ConsoleWindowMode: String, CaseIterable {
    case full = "Full Studio", compact = "Compact", mini = "Mini Player"
    var minimum: CGSize {
        switch self {
        case .full: return CGSize(width: 940,height: 620)
        case .compact: return CGSize(width: 400,height: 350)
        case .mini: return CGSize(width: 320,height: 150)
        }
    }
    var preferred: CGSize {
        switch self {
        case .full: return CGSize(width: 1280,height: 820)
        case .compact: return CGSize(width: 440,height: 420)
        case .mini: return CGSize(width: 340,height: 185)
        }
    }
}

struct AdaptiveConsole: View {
    @ObservedObject var model: WaveEQModel
    @AppStorage("waveeq.window.mode.v1") private var mode: ConsoleWindowMode = .full
    @AppStorage("waveeq.window.floating.v1") private var floating = false
    @AppStorage("waveeq.window.rememberFrame.v1") private var rememberFrame = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Console.Space.sm) {
                if mode != .full {
                    Image(systemName: "waveform").foregroundStyle(Console.Palette.amber)
                    Text("WAVEEQ").font(Console.Typeface.moduleTitle)
                    Toggle("System audio",isOn: Binding(get: { model.isActive },set: { if $0 { model.start() } else { model.stop() } }))
                        .toggleStyle(.power).help("System audio")
                }
                Spacer(minLength: 0)
                SettingsLink {
                    Image(systemName: "gearshape").font(Console.Typeface.key)
                        .padding(5).background(KeyCap())
                }.buttonStyle(.plain).help("Settings")
                if mode != .full {
                    Toggle("Pin",isOn: $floating).toggleStyle(.lampKey).help("Keep above other windows")
                }
                Menu {
                    ForEach(ConsoleWindowMode.allCases,id: \.self) { item in
                        Button((mode == item ? "✓ " : "") + item.rawValue) { mode = item }
                    }
                } label: {
                    Label(mode.rawValue,systemImage: "rectangle.on.rectangle")
                        .font(Console.Typeface.key).padding(.horizontal,7).padding(.vertical,4).background(KeyCap())
                }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                    .accessibilityLabel("Window layout")
            }.padding(.horizontal,Console.Space.md).padding(.vertical,Console.Space.xs)
                .background(Console.Palette.rackGap)
            if mode == .full {
                EqualizerView(model: model)
            } else {
                ScrollView {
                    VStack(spacing: Console.Space.md) {
                        if let warning = model.outputWarning { Note(warning,tone: .warning) }
                        if model.hasError { Note(model.message,tone: .warning) }
                        if model.spectrumEnabled {
                            SpectrumDisplay(store: model.meterStore,active: model.isActive,compact: true,
                                            graphHeight: mode == .mini ? 42 : 100)
                        } else {
                            Button("Enable spectrum") { model.setSpectrumEnabled(true) }.buttonStyle(.console)
                        }
                        if mode == .compact { compactControls }
                        volumeRow
                        HStack(spacing: Console.Space.sm) {
                            presetMenu
                            Toggle("FX Bypass",isOn: Binding(get: { model.effectsBypassed },set: { model.setEffectsBypassed($0) }))
                                .toggleStyle(LampKeyToggleStyle(hue: .red))
                        }
                        if mode == .compact {
                            HStack {
                                ForEach(SoundComparison.Slot.allCases,id: \.self) { slot in
                                    Button(slot.rawValue + (model.comparison.active == slot ? " •" : "")) {
                                        if model.comparison.snapshot(in: slot) == nil { model.captureComparison(slot) }
                                        else { model.selectComparison(slot) }
                                    }.buttonStyle(.console)
                                }
                                Menu("Capture") {
                                    Button("Save to A") { model.captureComparison(.a) }
                                    Button("Save to B") { model.captureComparison(.b) }
                                }.fixedSize()
                                Spacer()
                                Toggle("EQ",isOn: Binding(get: { model.settings.enabled },set: { model.setEnabled($0) })).toggleStyle(.lampKey)
                            }
                        }
                    }.padding(Console.Space.md)
                }.frame(maxWidth: .infinity,maxHeight: .infinity)
            }
        }
        .frame(minWidth: mode.minimum.width,minHeight: mode.minimum.height)
        .background(Console.Palette.chassis)
        .foregroundStyle(Console.Palette.ink)
        .tint(Console.Palette.ink)
        .preferredColorScheme(.dark)
        .background(WindowLayoutBridge(mode: mode,floating: floating,rememberFrame: rememberFrame))
    }

    private var compactControls: some View {
        HStack {
            ConsoleKnob(title: "Balance",value: Binding(get: { Double(model.balance) },set: { model.setBalance(Float($0)) }),
                        range: -1...1,reset: 0,step: 0.01,bipolar: true,size: .small,
                        format: { $0 == 0 ? "C" : String(format: "%@ %.0f%%",$0 < 0 ? "L" : "R",abs($0)*100) })
            ConsoleKnob(title: "Bass",value: Binding(get: { Double(model.enhancement.bassAmount) },set: { value in
                var next = model.enhancement; next.setBass(Float(value)); model.updateEnhancement(next)
            }),range: 0...6,reset: 3,step: 0.5,size: .small,format: { String(format: "%+.1f dB",$0) })
                .disabled(!model.enhancement.bassEnabled || model.effectsBypassed)
            Toggle("Bass",isOn: Binding(get: { model.enhancement.bassEnabled },set: { model.setBassEnabled($0) }))
                .toggleStyle(.lampKey).disabled(model.effectsBypassed)
        }
    }
    private var volumeRow: some View {
        HStack(spacing: Console.Space.sm) {
            Image(systemName: "speaker.wave.2").foregroundStyle(Console.Palette.inkMuted)
            Slider(value: Binding(get: { Double(model.master) },set: { model.setMaster(Float($0)) }),in: 0...1,step: 0.01)
                .tint(Console.Palette.amber).accessibilityLabel("Master volume")
            Readout(String(format: "%.0f%%",Double(model.master)*100),size: .small,minWidth: 40)
            Button { model.toggleMasterMute() } label: {
                Image(systemName: model.master == 0 ? "speaker.slash.fill" : "speaker.slash")
                    .foregroundStyle(model.master == 0 ? Console.Palette.red : Console.Palette.ink)
            }.buttonStyle(.consoleCompact).help(model.master == 0 ? "Unmute" : "Mute")
        }
    }
    private var presetMenu: some View {
        let id = model.selectedSoundPresetID
        let name = id == SoundPresetSelection.defaultID ? "Default" :
            EQPreset.allCases.first(where: { SoundPresetSelection.factoryID($0) == id })?.rawValue ??
            model.soundPresets.first(where: { SoundPresetSelection.userID($0) == id })?.name ?? "Custom"
        return DisplayMenu(title: "Sound preset",value: name,minWidth: 90) {
            Button("Default") { model.selectSoundPreset(SoundPresetSelection.defaultID) }
            ForEach(EQPreset.allCases) { preset in
                Button(preset.rawValue) { model.selectSoundPreset(SoundPresetSelection.factoryID(preset)) }
            }
            if !model.soundPresets.isEmpty {
                Divider()
                ForEach(model.soundPresets) { preset in
                    Button(preset.name) { model.selectSoundPreset(SoundPresetSelection.userID(preset)) }
                }
            }
        }
    }
}

/// Applies geometry to the existing window, never creates another audio model.
private struct WindowLayoutBridge: NSViewRepresentable {
    let mode: ConsoleWindowMode
    let floating: Bool
    let rememberFrame: Bool
    func makeNSView(context: Context) -> Probe {
        let view = Probe()
        view.mode = mode; view.floating = floating; view.rememberFrame = rememberFrame
        return view
    }
    func updateNSView(_ view: Probe,context: Context) {
        view.mode = mode; view.floating = floating; view.rememberFrame = rememberFrame
        view.schedule()
    }
    final class Probe: NSView {
        var mode: ConsoleWindowMode = .full
        var floating = false
        var rememberFrame = true
        private var applied: ConsoleWindowMode?
        private weak var appliedWindow: NSWindow?
        private var scheduled = false
        private var observers: [NSObjectProtocol] = []
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach { NotificationCenter.default.removeObserver($0) }
            observers.removeAll()
            if let window {
                for name in [NSWindow.didEndLiveResizeNotification,NSWindow.didMoveNotification] {
                    observers.append(NotificationCenter.default.addObserver(forName: name,object: window,queue: .main) { [weak self] _ in
                        self?.remember()
                    })
                }
            }
            schedule()
        }
        deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }
        private func key(_ mode: ConsoleWindowMode) -> String { "waveeq.window.frame.v1." + mode.rawValue }
        private func remember() {
            guard rememberFrame, let window, let applied, applied == mode, window === appliedWindow,
                  !window.styleMask.contains(.fullScreen), !window.isMiniaturized else { return }
            UserDefaults.standard.set(NSStringFromRect(window.frame),forKey: key(applied))
        }
        func schedule() {
            guard !scheduled else { return }
            scheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.scheduled = false
                self.apply()
            }
        }
        private func apply() {
            guard let window else { return }
            window.level = mode != .full && floating ? .floating : .normal
            guard !window.styleMask.contains(.fullScreen) else { return }
            guard applied != mode || appliedWindow !== window else { return }
            let old = window.frame
            if rememberFrame, let applied,appliedWindow === window {
                UserDefaults.standard.set(NSStringFromRect(old),forKey: key(applied))
            }
            window.contentMinSize = mode.minimum
            window.contentMaxSize = CGSize(width: 10000,height: 10000)
            let preferred = window.frameRect(forContentRect: CGRect(origin: .zero,size: mode.preferred)).size
            let minimum = window.frameRect(forContentRect: CGRect(origin: .zero,size: mode.minimum)).size
            let saved = rememberFrame ? UserDefaults.standard.string(forKey: key(mode)).map { NSRectFromString($0) } : nil
            var next = saved ?? CGRect(x: old.minX,y: old.maxY-preferred.height,width: preferred.width,height: preferred.height)
            if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
                next.size.width = min(max(minimum.width,next.width),max(minimum.width,visible.width))
                next.size.height = min(max(minimum.height,next.height),max(minimum.height,visible.height))
                next.origin.x = max(visible.minX,min(next.minX,visible.maxX-next.width))
                next.origin.y = max(visible.minY,min(next.minY,visible.maxY-next.height))
            }
            applied = mode; appliedWindow = window
            window.setFrame(next,display: true,animate: false)
            remember()
        }
    }
}
