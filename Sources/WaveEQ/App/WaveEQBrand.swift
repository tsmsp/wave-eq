import AppKit

@MainActor
enum WaveEQBrand {
    static let menuImage: NSImage = {
        let image = Bundle.main.url(forResource: "WaveEQMenu",withExtension: "png")
            .flatMap { NSImage(contentsOf: $0) } ??
            NSImage(systemSymbolName: "waveform",accessibilityDescription: "WaveEQ") ??
            NSImage(size: NSSize(width: 18,height: 18))
        image.size = NSSize(width: 18,height: 18)
        image.isTemplate = true
        return image
    }()

    static func showAbout() {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "Development"
        let build = info["CFBundleVersion"] as? String ?? "—"
        let credits = NSAttributedString(
            string: "System-wide sound. Studio control.\n\nNative macOS equalizer and per-app mixer.\nSwiftUI · Core Audio · Real-time DSP\n\nAudio is processed locally. No recording or telemetry.",
            attributes: [.font: NSFont.systemFont(ofSize: 11),.foregroundColor: NSColor.secondaryLabelColor])
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "WaveEQ",
            .applicationVersion: version,
            .version: build,
            .applicationIcon: NSApp.applicationIconImage ?? NSImage(),
            .credits: credits
        ])
    }
}
