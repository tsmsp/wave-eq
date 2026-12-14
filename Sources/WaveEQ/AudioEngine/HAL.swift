import CoreAudio
import Foundation
import AppKit
import WaveEQCore

enum AudioFailure: LocalizedError {
    case status(String, OSStatus)
    case unsupported(String)
    var errorDescription: String? {
        switch self {
        case let .status(op, status): return "\(op) failed (Core Audio \(status))."
        case let .unsupported(reason): return reason
        }
    }
}
enum HAL {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static func check(_ status: OSStatus, _ operation: String) throws {
        guard status == noErr else { throw AudioFailure.status(operation, status) }
    }
    static func read<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                        _ initial: T, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) throws -> T {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        try withUnsafeMutableBytes(of: &value) { raw in
            try check(AudioObjectGetPropertyData(object, &address, 0, nil, &size, raw.baseAddress!), "Read property \(selector)")
        }
        return value
    }
    static func ids(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) throws -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        try check(AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size), "Read list size")
        guard size > 0 else { return [] }
        var result = [AudioObjectID](repeating: 0, count: Int(size)/MemoryLayout<AudioObjectID>.size)
        try result.withUnsafeMutableBytes { raw in
            try check(AudioObjectGetPropertyData(object, &address, 0, nil, &size, raw.baseAddress!), "Read list")
        }
        return Array(result.prefix(Int(size)/MemoryLayout<AudioObjectID>.size))
    }
    static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) throws -> String {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var result: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        try check(AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result), "Read string")
        guard let result else { throw AudioFailure.unsupported("Missing audio property.") }
        return result.takeRetainedValue() as String
    }
    static func output() throws -> AudioObjectID {
        let id = try read(system, kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0))
        guard id != 0 else { throw AudioFailure.unsupported("No default audio output.") }
        return id
    }
    // Exclude aggregate/virtual devices, including WaveEQ's private routes.
    // Only advertise currently alive outputs with a supported stream format.
    static func outputDevices() throws -> [OutputDevice] {
        let devices = try ids(system, kAudioHardwarePropertyDevices)
        var result: [OutputDevice] = []
        var seen = Set<String>()
        for device in devices {
            guard let alive = try? read(device, kAudioDevicePropertyDeviceIsAlive, UInt32(0)), alive != 0,
                  let transport = try? read(device, kAudioDevicePropertyTransportType, UInt32(0)),
                  transport != kAudioDeviceTransportTypeAggregate,
                  transport != kAudioDeviceTransportTypeVirtual,
                  (try? validateOutput(device)) != nil,
                  let uid = try? string(device, kAudioDevicePropertyDeviceUID), !uid.isEmpty,
                  let name = try? string(device, kAudioObjectPropertyName), !name.isEmpty,
                  seen.insert(uid).inserted else { continue }
            result.append(OutputDevice(id: uid, objectID: device, name: name))
        }
        return result.sorted {
            let order = $0.name.localizedCaseInsensitiveCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }
    static func rate(_ device: AudioObjectID) throws -> Double {
        try read(device, kAudioDevicePropertyNominalSampleRate, Float64(0))
    }
    static func floatPCM(_ f: AudioStreamBasicDescription) -> Bool {
        f.mFormatID == kAudioFormatLinearPCM && f.mBitsPerChannel == 32 &&
        f.mFormatFlags & kAudioFormatFlagIsFloat != 0 &&
        f.mFormatFlags & kAudioFormatFlagIsBigEndian == 0 &&
        f.mChannelsPerFrame > 0 && f.mChannelsPerFrame <= 2
    }
    static func validateOutput(_ device: AudioObjectID) throws {
        let streams = try ids(device, kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput)
        let formats = try streams.map { try read($0, kAudioStreamPropertyVirtualFormat, AudioStreamBasicDescription()) }
        guard !formats.isEmpty, formats.allSatisfy(floatPCM),
              formats.reduce(0, { $0 + $1.mChannelsPerFrame }) <= 2 else {
            throw AudioFailure.unsupported("This build supports mono/stereo float PCM outputs only. Original audio remains enabled.")
        }
    }
    static func processes() throws -> [AudioApplication] {
        let objects = try ids(system, kAudioHardwarePropertyProcessObjectList)
        let apps = NSWorkspace.shared.runningApplications
        var groups: [String: AudioApplication] = [:]
        for object in objects {
            guard let pid = try? read(object, kAudioProcessPropertyPID, pid_t(0)),
                  pid != ProcessInfo.processInfo.processIdentifier, pid > 0 else { continue }
            let running = NSRunningApplication(processIdentifier: pid)
            let bundle = (try? string(object, kAudioProcessPropertyBundleID)) ?? running?.bundleIdentifier ?? ""
            // Browser helper bundle IDs commonly have the parent bundle as a prefix.
            let parent = apps.filter { app in
                guard app.activationPolicy == .regular, let id = app.bundleIdentifier, !bundle.isEmpty else { return false }
                return bundle == id || bundle.hasPrefix(id + ".")
            }.max { ($0.bundleIdentifier?.count ?? 0) < ($1.bundleIdentifier?.count ?? 0) }
            let app = parent ?? running
            let key = parent?.bundleIdentifier ?? (bundle.isEmpty ? "pid:\(pid)" : bundle)
            let active = (try? read(object, kAudioProcessPropertyIsRunningOutput, UInt32(0))) == 1
            let name = app?.localizedName ?? (bundle.isEmpty ? "Process \(pid)" : bundle)
            var entry = groups[key] ?? AudioApplication(id: key, name: name, objects: [], active: false)
            entry.objects.append(object)
            entry.active = entry.active || active
            groups[key] = entry
        }
        return groups.values.map { app in
            var app = app
            app.objects.sort()
            return app
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    static func ownObjects() throws -> [AudioObjectID] {
        try ids(system, kAudioHardwarePropertyProcessObjectList).filter {
            (try? read($0, kAudioProcessPropertyPID, pid_t(0))) == ProcessInfo.processInfo.processIdentifier
        }
    }
}
struct AudioApplication: Identifiable, Equatable {
    let id: String
    let name: String
    var objects: [AudioObjectID]
    var active: Bool
}
