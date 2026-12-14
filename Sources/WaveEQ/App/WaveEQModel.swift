import AppKit
import CoreAudio
import SwiftUI
import WaveEQCore

@MainActor
final class WaveEQModel: ObservableObject {
    @Published private(set) var effectsBypassed = false
    @Published private(set) var comparison = SoundComparison()
    @Published private(set) var enhancement = ToneEnhancement()
    @Published private(set) var loudness = LoudnessSettings()
    @Published private(set) var settings: EQSettings
    @Published private(set) var eqMode = "Advanced"
    @Published private(set) var apps: [AudioApplication] = []
    @Published private(set) var volumes: [String: Float] = [:]
    @Published private(set) var master: Float = 1
    @Published private(set) var balance: Float = 0
    @Published private(set) var spectrumEnabled = true
    @Published private(set) var limiter = LimiterSettings()
    @Published private(set) var stereo = StereoSettings()
    @Published private(set) var compressor = CompressorSettings()
    @Published private(set) var exciter = ExciterSettings()
    @Published private(set) var space = AcousticSpaceSettings()
    @Published private(set) var echo = EchoDelaySettings()
    @Published private(set) var boosterDB: Float = 0
    @Published private(set) var boosterAvailable = false
    let meterStore = MeterStore()
    @Published private(set) var preferredSoundPresetID = SoundPresetSelection.custom
    @Published private(set) var soundPresets: [SoundPreset] = []
    @Published private(set) var profiles: [PresetProfile] = []
    @Published private(set) var selectedPresetID = PresetSelection.custom
    @Published private(set) var isActive = false
    @Published private(set) var outputName = "Default output"
    @Published private(set) var outputSampleRate: Double = 48000
    @Published private(set) var outputDevices: [OutputDevice] = []
    @Published private(set) var selectedOutputUID = ""
    @Published private(set) var currentOutputUID: String?
    @Published private(set) var deviceProfiles: [String:DeviceProfile] = [:]
    @Published private(set) var autoDeviceProfiles = true
    @Published private(set) var headphoneCorrections: [String:HeadphoneCorrection] = [:]
    @Published private(set) var defaultOutputName = "Default output"
    @Published private(set) var outputWarning: String?
    @Published private(set) var message = "Enable system audio to begin."
    @Published private(set) var hasError = false
    private let engine = SystemAudioEngine()
    private let defaults = UserDefaults.standard
    private var storageKey: String { eqMode == "Expert" ? "waveeq.expertSettings.v1" : "waveeq.settings.v1" }
    private var selectionKey: String { eqMode == "Expert" ? "waveeq.expertPreset.v1" : "waveeq.selectedPreset.v1" }
    private var timer: Timer?
    private var meterTimer: Timer?
    private var lifecycleObservers: [NSObjectProtocol] = []
    private var sleeping = false
    private var resumeAfterWake = false
    private var wakeTask: Task<Void, Never>?
    private var previousVolumes: [String: Float] = [:]
    private var previousMaster: Float = 1

    init() {
        settings = Self.load(EQSettings.self, key: "waveeq.settings.v1") ?? EQSettings()
        let savedMode = defaults.string(forKey: "waveeq.eqMode.v1") ?? "Advanced"
        eqMode = ["Basic","Advanced","Expert"].contains(savedMode) ? savedMode : "Advanced"
        if eqMode == "Expert" {
            settings = Self.load(EQSettings.self,key: "waveeq.expertSettings.v1") ?? EQSettings(enabled: settings.enabled,expertBands: ExpertEQ.flat)
            if settings.expertBands == nil { settings = EQSettings(enabled: settings.enabled,expertBands: ExpertEQ.flat) }
        }
        preferredSoundPresetID = defaults.string(forKey: "waveeq.soundPresetSelection.v1") ?? SoundPresetSelection.custom
        soundPresets = (Self.load([SoundPreset].self, key: "waveeq.soundPresets.v1") ?? []).filter { $0.snapshot.valid && !SoundPreset.cleanName($0.name).isEmpty }
        profiles = Self.load([PresetProfile].self, key: "waveeq.profiles.v1") ?? []
        volumes = (Self.load([String: Float].self, key: "waveeq.volumes.v1") ?? [:]).filter {
            $0.value.isFinite && $0.value >= 0 && $0.value <= 1
        }
        previousVolumes = (Self.load([String: Float].self, key: "waveeq.previousVolumes.v1") ?? [:]).filter {
            $0.value.isFinite && $0.value > 0 && $0.value <= 1
        }
        if let saved = Self.load(Float.self, key: "waveeq.master.v1"), saved.isFinite {
            master = min(1,max(0,saved))
        }
        if let saved = Self.load(Float.self, key: "waveeq.previousMaster.v1"), saved.isFinite, saved > 0, saved <= 1 {
            previousMaster = saved
        }
        if let saved = Self.load(Float.self, key: "waveeq.balance.v1"), saved.isFinite {
            balance = StereoBalance.centered(saved)
        }
        spectrumEnabled = defaults.object(forKey: "waveeq.spectrumEnabled.v1") as? Bool ?? true
        limiter = Self.load(LimiterSettings.self,key: "waveeq.limiter.v1") ?? LimiterSettings()
        stereo = Self.load(StereoSettings.self,key: "waveeq.stereo.v1") ?? StereoSettings()
        compressor = Self.load(CompressorSettings.self,key: "waveeq.compressor.v1") ?? CompressorSettings()
        exciter = Self.load(ExciterSettings.self,key: "waveeq.exciter.v1") ?? ExciterSettings()
        deviceProfiles = (Self.load([String:DeviceProfile].self,key: "waveeq.deviceProfiles.v1") ?? [:]).filter { !$0.key.isEmpty && $0.key == $0.value.id }
        autoDeviceProfiles = defaults.object(forKey: "waveeq.autoDeviceProfiles.v1") as? Bool ?? true
        headphoneCorrections = (Self.load([String:HeadphoneCorrection].self,key: "waveeq.headphoneCorrections.v1") ?? [:]).filter { !$0.key.isEmpty }
        space = Self.load(AcousticSpaceSettings.self,key: "waveeq.acousticSpace.v1") ?? AcousticSpaceSettings()
        echo = Self.load(EchoDelaySettings.self,key: "waveeq.echoDelay.v1") ?? EchoDelaySettings()
        loudness = Self.load(LoudnessSettings.self,key: "waveeq.loudness.v1") ?? LoudnessSettings()
        enhancement = Self.load(ToneEnhancement.self,key: "waveeq.enhancement.v1") ?? ToneEnhancement()
        engine.setEnhancement(enhancement)
        engine.setLoudness(loudness)
        engine.setEcho(echo)
        engine.setSpace(space)
        engine.setExciter(exciter)
        engine.setCompressor(compressor)
        engine.setStereo(stereo)
        engine.setLimiter(limiter)
        engine.setSpectrumEnabled(spectrumEnabled)
        engine.setBalance(balance)
        selectedPresetID = PresetSelection.resolve(defaults.string(forKey: selectionKey), settings: settings, profiles: profiles)
        refresh()
        installLifecycleObservers()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        timer?.tolerance = 0.15
    }
    private func startMeterTimer() {
        guard meterTimer == nil, isActive, !sleeping else { return }
        let next = Timer(timeInterval: 0.1,repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isActive, !self.sleeping else { return }
                self.meterStore.update(self.engine.meters())
            }
        }
        next.tolerance = 0.015
        RunLoop.main.add(next,forMode: .common)
        meterTimer = next
    }
    private func stopMeterTimer() {
        meterTimer?.invalidate()
        meterTimer = nil
        meterStore.update([:])
    }
    private func installLifecycleObservers() {
        let center = NSWorkspace.shared.notificationCenter
        lifecycleObservers.append(center.addObserver(forName: NSWorkspace.willSleepNotification,object: nil,queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.prepareForSleep() }
        })
        lifecycleObservers.append(center.addObserver(forName: NSWorkspace.didWakeNotification,object: nil,queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.recoverAfterWake() }
        })
    }
    private func prepareForSleep() {
        guard !sleeping else { return }
        wakeTask?.cancel()
        wakeTask = nil
        resumeAfterWake = isActive || resumeAfterWake
        sleeping = true
        engine.stop()
        isActive = false
        stopMeterTimer()
        syncBooster()
        if resumeAfterWake { message = "Audio paused for system sleep." }
    }
    private func recoverAfterWake() {
        guard sleeping else { return }
        sleeping = false
        wakeTask?.cancel()
        wakeTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            guard let self, !Task.isCancelled, !self.sleeping else { return }
            let resume = self.resumeAfterWake
            self.resumeAfterWake = false
            self.wakeTask = nil
            if resume { self.start() }
            else { self.refresh() }
        }
    }
    private static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
    func refresh() {
        guard !sleeping, wakeTask == nil else { return }
        defer { syncBooster() }
        do {
            let next = try HAL.processes()
            if apps != next { apps = next }
            // An inventory error must not itself interrupt an existing route.
            if let devices = try? HAL.outputDevices() {
                if outputDevices != devices { outputDevices = devices }
                let available = OutputSelection.availableUID(selectedOutputUID, devices: devices)
                if available != selectedOutputUID {
                    selectedOutputUID = available
                    outputWarning = "Selected output unavailable. Following system output."
                }
            }
            let defaultDevice = try? HAL.output()
            if let defaultDevice {
                let name = (try? HAL.string(defaultDevice, kAudioObjectPropertyName)) ?? "Default output"
                if defaultOutputName != name { defaultOutputName = name }
            }
            let selected = OutputSelection.resolve(uid: selectedOutputUID, devices: outputDevices)
            guard let device = selected?.objectID ?? defaultDevice else {
                throw AudioFailure.unsupported("No audio output available.")
            }
            let name = selected?.name ?? defaultOutputName
            if outputName != name { outputName = name }
            if let rate = try? HAL.rate(device), rate.isFinite, rate > 0, rate != outputSampleRate { outputSampleRate = rate }
            trackProfileOutput(device)
            if isActive {
                do {
                    try engine.reconcile(apps: apps, settings: settings, volumes: volumes, master: master, output: device)
                } catch {
                    // Only try the fallback once; do not silently keep retrying a failing device.
                    guard selected != nil, let fallback = defaultDevice, fallback != device else { throw error }
                    engine.stop()
                    selectedOutputUID = ""
                    outputName = defaultOutputName
                    if let rate = try? HAL.rate(fallback), rate.isFinite, rate > 0 { outputSampleRate = rate }
                    outputWarning = "Selected output failed. Using system output: " + error.localizedDescription
                    NSLog("[WaveEQ] %@", outputWarning ?? "")
                    trackProfileOutput(fallback)
                    try engine.reconcile(apps: apps, settings: settings, volumes: volumes, master: master, output: fallback)
                }
            }
        } catch {
            engine.stop()
            currentOutputUID = nil
            engine.setCorrection(nil)
            isActive = false
            stopMeterTimer()
            hasError = true
            message = error.localizedDescription
            NSLog("[WaveEQ] Audio stopped: %@", message)
        }
    }
    var currentDeviceProfile: DeviceProfile? {
        currentOutputUID.flatMap { deviceProfiles[$0] }
    }
    private func trackProfileOutput(_ device: AudioObjectID) {
        // Match the actual resolved output, including system default/fallback.
        // Never guess by name, nor use a transient object ID as persistent identity.
        let raw = try? HAL.string(device,kAudioDevicePropertyDeviceUID)
        let uid = raw.flatMap { $0.isEmpty ? nil : $0 }
        guard uid != currentOutputUID else { return }
        let previous = currentOutputUID
        let oldCorrection=HeadphoneCorrection.active(uid: previous,profiles: headphoneCorrections)
        let newCorrection=HeadphoneCorrection.active(uid: uid,profiles: headphoneCorrections)
        // Never send a new device's correction to the previous route.
        if oldCorrection != nil || newCorrection != nil { engine.stop() }
        currentOutputUID = uid
        engine.setCorrection(newCorrection)
        if let recall = DeviceProfileRecall.resolve(uid: uid,previousUID: previous,automatic: autoDeviceProfiles,profiles: deviceProfiles) {
            // Stop the previous route before changing its processing parameters.
            // Reconcile creates the new output using the recalled configuration.
            engine.stop()
            applyDeviceSettings(recall)
        }
    }
    var currentCorrection: HeadphoneCorrection? {
        currentOutputUID.flatMap { headphoneCorrections[$0] }
    }
    func importCorrection(name: String,source: String,uid: String) throws {
        guard uid==currentOutputUID else { throw CorrectionImportError.invalid("Output changed. Reopen the import for the intended device.") }
        let profile=try HeadphoneCorrection(name: name,source: source)
        headphoneCorrections[uid]=profile
        updateCorrection()
    }
    func setCorrectionEnabled(_ enabled: Bool) {
        guard let uid=currentOutputUID,var profile=headphoneCorrections[uid] else { return }
        profile.enabled=enabled
        headphoneCorrections[uid]=profile
        updateCorrection()
    }
    func deleteCorrection(uid: String) {
        guard uid==currentOutputUID else { return }
        headphoneCorrections.removeValue(forKey: uid)
        updateCorrection()
    }
    private func updateCorrection() {
        engine.setBoosterDB(0)
        engine.setCorrection(HeadphoneCorrection.active(uid: currentOutputUID,profiles: headphoneCorrections))
        engine.apply(settings,volumes: volumes,master: master)
        save(headphoneCorrections,key: "waveeq.headphoneCorrections.v1")
        syncBooster()
    }
    func setAutoDeviceProfiles(_ enabled: Bool) {
        guard enabled != autoDeviceProfiles else { return }
        autoDeviceProfiles = enabled
        defaults.set(enabled,forKey: "waveeq.autoDeviceProfiles.v1")
        if let recall = DeviceProfileRecall.resolve(uid: currentOutputUID,previousUID: nil,automatic: enabled,profiles: deviceProfiles) {
            applyDeviceSettings(recall)
        }
    }
    func saveDeviceProfile() {
        guard let uid=currentOutputUID else { return }
        let graphic = eqMode=="Expert" ? (Self.load(EQSettings.self,key: "waveeq.settings.v1") ?? EQSettings()) : settings
        let expert = eqMode=="Expert" ? settings : (Self.load(EQSettings.self,key: "waveeq.expertSettings.v1") ?? EQSettings(expertBands: ExpertEQ.flat))
        let snapshot=DeviceProfileSettings(graphic: graphic,expert: expert,mode: eqMode,balance: balance,
                                           stereo: stereo,compressor: compressor,exciter: exciter)
        deviceProfiles[uid]=DeviceProfile(id: uid,name: outputName,settings: snapshot)
        save(deviceProfiles,key: "waveeq.deviceProfiles.v1")
    }
    func recallDeviceProfile() {
        guard let profile=currentDeviceProfile else { return }
        applyDeviceSettings(profile.settings)
    }
    func deleteDeviceProfile() {
        guard let uid=currentOutputUID else { return }
        deviceProfiles.removeValue(forKey: uid)
        save(deviceProfiles,key: "waveeq.deviceProfiles.v1")
    }
    private func applyDeviceSettings(_ value: DeviceProfileSettings) {
        let snapshot=value.normalized
        engine.setBoosterDB(0)
        eqMode=snapshot.mode
        settings=snapshot.activeEQ
        defaults.set(eqMode,forKey: "waveeq.eqMode.v1")
        save(snapshot.graphic,key: "waveeq.settings.v1")
        save(snapshot.expert,key: "waveeq.expertSettings.v1")
        let graphicSelection=PresetSelection.resolve(nil,settings: snapshot.graphic,profiles: profiles)
        let expertSelection=PresetSelection.resolve(nil,settings: snapshot.expert,profiles: profiles)
        defaults.set(graphicSelection,forKey: "waveeq.selectedPreset.v1")
        defaults.set(expertSelection,forKey: "waveeq.expertPreset.v1")
        selectedPresetID=eqMode=="Expert" ? expertSelection : graphicSelection
        // These setters persist only the working settings, never the profile bank.
        setBalance(snapshot.balance)
        updateStereo(snapshot.stereo)
        updateCompressor(snapshot.compressor)
        updateExciter(snapshot.exciter)
        engine.apply(settings,volumes: volumes,master: master)
        syncBooster()
    }
    func selectOutput(_ uid: String) {
        guard uid != selectedOutputUID else { return }
        guard uid.isEmpty || OutputSelection.resolve(uid: uid, devices: outputDevices) != nil else {
            outputWarning = "Selected output is no longer available."
            return
        }
        selectedOutputUID = uid
        outputWarning = nil
        if !isActive { hasError = false; message = "Enable system audio to begin." }
        refresh()
    }
    func start() {
        guard !isActive, !sleeping else { return }
        wakeTask?.cancel()
        wakeTask = nil
        resumeAfterWake = false
        hasError = false
        isActive = true
        message = "System audio processing enabled."
        refresh()
        startMeterTimer()
    }
    func stop() {
        wakeTask?.cancel()
        wakeTask = nil
        resumeAfterWake = false
        engine.stop()
        isActive = false
        syncBooster()
        stopMeterTimer()
        hasError = false
        message = "System audio disabled. Original output restored."
    }
    private func update(_ next: EQSettings, selection: String? = nil) {
        settings = next
        if let selection { selectedPresetID = selection }
        engine.apply(next, volumes: volumes, master: master)
        save(next, key: storageKey)
        defaults.set(selectedPresetID, forKey: selectionKey)
    }
    func setEQMode(_ mode: String) {
        guard ["Basic","Advanced","Expert"].contains(mode),mode != eqMode else { return }
        let wasExpert = eqMode == "Expert"
        let enabled = settings.enabled
        eqMode = mode
        defaults.set(mode,forKey: "waveeq.eqMode.v1")
        guard wasExpert != (mode == "Expert") else { return }
        var next = Self.load(EQSettings.self,key: storageKey) ?? (mode == "Expert" ? EQSettings(expertBands: ExpertEQ.flat) : EQSettings())
        if mode == "Expert" && next.expertBands == nil { next = EQSettings(expertBands: ExpertEQ.flat) }
        if mode != "Expert" && next.expertBands != nil { next = EQSettings() }
        next.enabled = enabled
        update(next,selection: PresetSelection.resolve(defaults.string(forKey: selectionKey),settings: next,profiles: profiles))
    }
    var visibleProfiles: [PresetProfile] {
        profiles.filter { ($0.settings.expertBands != nil) == (eqMode == "Expert") }
    }
    func resetEQ() {
        if eqMode == "Expert" { update(EQSettings(enabled: settings.enabled,expertBands: ExpertEQ.flat),selection: PresetSelection.custom) }
        else { selectPreset(.flat) }
    }
    func setExpertBand(_ band: ExpertBand,index: Int) {
        guard eqMode == "Expert" else { return }
        var next = settings
        next.setExpertBand(band,at: index)
        update(next,selection: PresetSelection.custom)
    }
    func setGain(_ value: Float, index: Int) {
        var next = settings; next.setGain(value, at: index); update(next, selection: PresetSelection.custom)
    }
    func setTone(_ group: ToneGroup, value: Float) {
        update(group.applying(value, to: settings), selection: PresetSelection.custom)
    }
    func setPreamp(_ value: Float) {
        var next = settings; next.setPreamp(value); update(next, selection: PresetSelection.custom)
    }
    func setEnabled(_ enabled: Bool) {
        var next = settings; next.enabled = enabled; update(next)
    }
    func selectPreset(_ preset: EQPreset) {
        guard eqMode != "Expert" else { return }
        update(EQSettings(gains: preset.gains, preamp: 0, enabled: settings.enabled), selection: PresetSelection.builtinID(preset))
    }
    func selectPresetID(_ id: String) {
        if id == PresetSelection.custom { return }
        if let preset = EQPreset.allCases.first(where: { PresetSelection.builtinID($0) == id }) {
            selectPreset(preset)
        } else if let profile = visibleProfiles.first(where: { $0.selectionID == id }) {
            var next = profile.settings
            next.enabled = settings.enabled
            update(next, selection: id)
        }
    }
    var selectedProfile: PresetProfile? { profiles.first { $0.selectionID == selectedPresetID } }
    func setEffectsBypassed(_ value: Bool) {
        effectsBypassed = value
        engine.setEffectsBypassed(value,settings: settings,volumes: volumes,master: master)
        syncBooster()
    }
    func captureComparison(_ slot: SoundComparison.Slot) {
        comparison.capture(soundSnapshot(),in: slot)
    }
    func selectComparison(_ slot: SoundComparison.Slot) {
        var next = comparison
        guard let snapshot = next.switchTo(slot,current: soundSnapshot()) else { return }
        comparison = next
        applySound(snapshot)
    }
    func soundSnapshot() -> SoundSnapshot {
        var s = SoundSnapshot()
        s.graphic = eqMode == "Expert" ? (Self.load(EQSettings.self,key: "waveeq.settings.v1") ?? EQSettings()) : settings
        s.expert = eqMode == "Expert" ? settings : (Self.load(EQSettings.self,key: "waveeq.expertSettings.v1") ?? EQSettings(expertBands: ExpertEQ.flat))
        s.mode = eqMode; s.balance = balance; s.limiter = limiter
        s.stereo = stereo; s.compressor = compressor; s.exciter = exciter; s.space = space; s.echo = echo; s.enhancement = enhancement
        return s
    }
    var selectedSoundPresetID: String {
        SoundPresetSelection.resolve(preferredSoundPresetID,current: soundSnapshot(),presets: soundPresets)
    }
    func selectSoundPreset(_ id: String) {
        if id == SoundPresetSelection.defaultID {
            applySound(SoundSnapshot(),selection: id)
        } else if let p = EQPreset.allCases.first(where: { SoundPresetSelection.factoryID($0) == id }) {
            applySound(SoundPresetSelection.factorySnapshot(p),selection: id)
        } else if let p = soundPresets.first(where: { SoundPresetSelection.userID($0) == id }) {
            applySound(p.snapshot,selection: id)
        }
    }
    private func rememberSoundSelection(_ id: String) {
        preferredSoundPresetID = id
        defaults.set(id,forKey: "waveeq.soundPresetSelection.v1")
    }
    func applySound(_ s: SoundSnapshot, selection: String = SoundPresetSelection.custom) {
        guard s.valid else { return }
        engine.setBoosterDB(0)
        eqMode = s.mode
        defaults.set(eqMode,forKey: "waveeq.eqMode.v1")
        save(s.graphic,key: "waveeq.settings.v1")
        save(s.expert,key: "waveeq.expertSettings.v1")
        defaults.set(PresetSelection.custom,forKey: "waveeq.selectedPreset.v1")
        defaults.set(PresetSelection.custom,forKey: "waveeq.expertPreset.v1")
        updateLimiter(s.limiter)
        setBalance(s.balance)
        updateStereo(s.stereo)
        updateCompressor(s.compressor)
        updateExciter(s.exciter)
        updateSpace(s.space)
        updateEcho(s.echo)
        updateEnhancement(s.enhancement)
        update(eqMode == "Expert" ? s.expert : s.graphic, selection: PresetSelection.custom)
        rememberSoundSelection(selection)
        syncBooster()
    }
    func addSoundPreset(_ preset: SoundPreset, select: Bool = false) {
        guard preset.snapshot.valid, !SoundPreset.cleanName(preset.name).isEmpty,
              !soundPresets.contains(where: { $0.id == preset.id }) else { return }
        soundPresets.append(preset)
        saveSoundPresets()
        if select { rememberSoundSelection(SoundPresetSelection.userID(preset)) }
    }
    func editSoundPreset(_ id: UUID, name: String? = nil, capture: Bool = false, favorite: Bool? = nil) {
        guard let i = soundPresets.firstIndex(where: { $0.id == id }) else { return }
        if let name {
            let clean = SoundPreset.cleanName(name)
            guard !clean.isEmpty else { return }
            soundPresets[i].name = clean
        }
        if capture {
            soundPresets[i].snapshot = soundSnapshot()
            rememberSoundSelection(SoundPresetSelection.userID(soundPresets[i]))
        }
        if let favorite { soundPresets[i].favorite = favorite }
        saveSoundPresets()
    }
    func deleteSoundPreset(_ id: UUID) {
        soundPresets.removeAll { $0.id == id }
        if preferredSoundPresetID == "user:" + id.uuidString { rememberSoundSelection(SoundPresetSelection.custom) }
        saveSoundPresets()
    }
    private func saveSoundPresets() { save(soundPresets,key: "waveeq.soundPresets.v1") }
    func saveProfile(name: String) {
        let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        guard !name.isEmpty else { return }
        let profile = PresetProfile(name: name, settings: settings)
        profiles.append(profile)
        save(profiles, key: "waveeq.profiles.v1")
        update(settings, selection: profile.selectionID)
    }
    func deleteSelectedProfile() {
        guard let profile = selectedProfile else { return }
        profiles.removeAll { $0.id == profile.id }
        save(profiles, key: "waveeq.profiles.v1")
        update(settings, selection: PresetSelection.custom)
    }
    func setMaster(_ level: Float) {
        master = min(1,max(0,level))
        if master > 0 { previousMaster = master }
        save(master, key: "waveeq.master.v1")
        save(previousMaster, key: "waveeq.previousMaster.v1")
        engine.apply(settings, volumes: volumes, master: master)
    }
    func updateEnhancement(_ value: ToneEnhancement) {
        enhancement = value
        engine.setEnhancement(value)
        engine.apply(settings,volumes: volumes,master: master)
        save(value,key: "waveeq.enhancement.v1")
    }
    func setBassEnabled(_ enabled: Bool) {
        var next = enhancement; next.bassEnabled = enabled; updateEnhancement(next)
    }
    func setVoiceEnabled(_ enabled: Bool) {
        var next = enhancement; next.voiceEnabled = enabled; updateEnhancement(next)
    }
    func updateLoudness(_ next: LoudnessSettings) {
        loudness = next
        engine.setLoudness(next)
        save(next,key: "waveeq.loudness.v1")
    }
    func setLoudnessEnabled(_ enabled: Bool) {
        var next = loudness; next.enabled = enabled; updateLoudness(next)
    }
    func updateEcho(_ next: EchoDelaySettings) {
        echo=next
        engine.setEcho(next)
        save(next,key: "waveeq.echoDelay.v1")
    }
    func setEchoEnabled(_ enabled: Bool) {
        var next=echo;next.enabled=enabled;updateEcho(next)
    }
    func selectEcho(_ preset: EchoPreset) {
        var next=echo;next.select(preset);updateEcho(next)
    }
    func resetEcho() {
        var next=echo;next.reset();updateEcho(next)
    }
    func updateSpace(_ next: AcousticSpaceSettings) {
        space=next
        engine.setSpace(next)
        save(next,key: "waveeq.acousticSpace.v1")
    }
    func setSpaceEnabled(_ enabled: Bool) {
        var next=space;next.enabled=enabled;updateSpace(next)
    }
    func selectSpace(_ preset: AcousticSpace) {
        var next=space;next.select(preset);updateSpace(next)
    }
    func resetSpace() {
        var next=space;next.reset();updateSpace(next)
    }
    func updateExciter(_ next: ExciterSettings) {
        exciter = next
        engine.setExciter(next)
        save(next,key: "waveeq.exciter.v1")
    }
    func setExciterEnabled(_ enabled: Bool) {
        var next = exciter; next.enabled = enabled; updateExciter(next)
    }
    func resetExciter() { updateExciter(ExciterSettings(enabled: exciter.enabled)) }
    func updateCompressor(_ next: CompressorSettings) {
        compressor = next
        engine.setCompressor(next)
        save(next,key: "waveeq.compressor.v1")
    }
    func setCompressorEnabled(_ enabled: Bool) {
        var next = compressor; next.enabled = enabled; updateCompressor(next)
    }
    func resetCompressor() { updateCompressor(CompressorSettings(enabled: compressor.enabled)) }
    func setStereoEnabled(_ enabled: Bool) {
        var next = stereo; next.enabled = enabled; updateStereo(next)
    }
    func setStereoMono(_ mono: Bool) {
        var next = stereo; next.mono = mono; updateStereo(next)
    }
    func setStereoWidth(_ width: Float) {
        var next = stereo; next.setWidth(width); updateStereo(next)
    }
    func setStereoCrossfeed(_ crossfeed: Float) {
        var next = stereo; next.setCrossfeed(crossfeed); updateStereo(next)
    }
    func resetStereo() { updateStereo(StereoSettings(enabled: stereo.enabled)) }
    private func updateStereo(_ next: StereoSettings) {
        stereo = next
        engine.setStereo(next)
        save(next,key: "waveeq.stereo.v1")
    }
    func setBalance(_ value: Float) {
        balance = StereoBalance.centered(value)
        engine.setBalance(balance)
        save(balance, key: "waveeq.balance.v1")
    }
    private func syncBooster() {
        let available = isActive && engine.canBoost
        if boosterAvailable != available { boosterAvailable = available }
        if boosterDB != engine.boosterDB { boosterDB = engine.boosterDB }
    }
    func setBoosterDB(_ value: Float) {
        engine.setBoosterDB(isActive ? value : 0)
        syncBooster()
    }
    func setLimiterEnabled(_ enabled: Bool) {
        var next = limiter
        next.enabled = enabled
        updateLimiter(next)
    }
    func setLimiterCeiling(_ value: Float) {
        var next = limiter
        next.setCeiling(value)
        updateLimiter(next)
    }
    private func updateLimiter(_ next: LimiterSettings) {
        limiter = next
        engine.setLimiter(next)
        syncBooster()
        save(next,key: "waveeq.limiter.v1")
    }
    func setSpectrumEnabled(_ enabled: Bool) {
        spectrumEnabled = enabled
        defaults.set(enabled, forKey: "waveeq.spectrumEnabled.v1")
        engine.setSpectrumEnabled(enabled)
        meterStore.update(engine.meters())
    }
    func toggleMasterMute() {
        setMaster(master == 0 ? previousMaster : 0)
    }
    func setVolume(_ level: Float, for key: String) {
        let value = min(1,max(0,level))
        volumes[key] = value
        if value > 0 { previousVolumes[key] = value }
        engine.apply(settings, volumes: volumes, master: master)
        save(volumes, key: "waveeq.volumes.v1")
        save(previousVolumes, key: "waveeq.previousVolumes.v1")
    }
    func toggleMute(_ key: String) {
        setVolume((volumes[key] ?? 1) == 0 ? (previousVolumes[key] ?? 1) : 0, for: key)
    }
    func resetMixer() {
        volumes.removeAll()
        previousVolumes.removeAll()
        engine.apply(settings, volumes: volumes, master: master)
        save(volumes, key: "waveeq.volumes.v1")
        save(previousVolumes, key: "waveeq.previousVolumes.v1")
    }
}
