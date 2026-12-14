import AppKit
import SwiftUI

/// Single source of truth for WaveEQ's visual language: an analog console
/// built from graphite chassis, brushed faceplates, smoked-glass displays and
/// amber lamps. Components read from here; views never hardcode values.
enum Console {
    // MARK: Color
    enum Palette {
        /// Window chassis behind the rack.
        static let chassis = Color(hex: 0x1E2023)
        /// Gaps between rack modules and the inside of rails.
        static let rackGap = Color(hex: 0x16181A)
        static let faceplateTop = Color(hex: 0x34373C)
        static let faceplate = Color(hex: 0x2C2F33)
        static let faceplateBottom = Color(hex: 0x27292D)
        static let headerTop = Color(hex: 0x3D4147)
        static let headerBottom = Color(hex: 0x313439)
        /// Recessed wells for graphs, meters and slots.
        static let well = Color(hex: 0x0E0F10)
        static let groove = Color(hex: 0x08090A)
        /// Smoked display glass, tinted warm so amber text reads as phosphor.
        static let glassTop = Color(hex: 0x17140F)
        static let glassBottom = Color(hex: 0x0C0B09)

        static let bevelLight = Color.white.opacity(0.09)
        static let bevelDark = Color.black.opacity(0.55)
        static let seam = Color.black.opacity(0.65)

        /// Silkscreen inks.
        static let ink = Color(hex: 0xE4E1DA)
        static let inkMuted = Color(hex: 0x9C9A93)
        static let inkFaint = Color(hex: 0x66655F)

        /// Lamp colors.
        static let amber = Color(hex: 0xFFA83A)
        static let amberDim = Color(hex: 0x86602E)
        static let amberUnlit = Color(hex: 0x2E2418)
        static let red = Color(hex: 0xFF5B3D)
        static let redDim = Color(hex: 0x5A2216)
        static let meterGreen = Color(hex: 0x7BD15A)
        static let meterYellow = Color(hex: 0xF5C542)
        static let meterRed = Color(hex: 0xFF5B3D)

        /// Aluminium knob cap and fader cap.
        static let alloyLight = Color(hex: 0xC9CBCE)
        static let alloyMid = Color(hex: 0x8E9196)
        static let alloyDark = Color(hex: 0x4E5156)
        static let skirt = Color(hex: 0x1A1B1D)
        static let keyTop = Color(hex: 0x44484E)
        static let keyBottom = Color(hex: 0x2F3236)
    }

    // MARK: Typography
    enum Typeface {
        /// Engraved module titles.
        static let moduleTitle = Font.system(size: 11, weight: .semibold).width(.condensed)
        /// Control legends under knobs, faders and keys.
        static let legend = Font.system(size: 9.5, weight: .medium).width(.condensed)
        static let legendSmall = Font.system(size: 8.5, weight: .medium).width(.condensed)
        static let body = Font.system(size: 12)
        static let bodyStrong = Font.system(size: 12, weight: .semibold)
        static let caption = Font.system(size: 10.5)
        static let key = Font.system(size: 10.5, weight: .semibold).width(.condensed)
        static let readout = Font.system(size: 11, weight: .medium, design: .monospaced)
        static let readoutSmall = Font.system(size: 9.5, weight: .medium, design: .monospaced)
        static let readoutLarge = Font.system(size: 15, weight: .medium, design: .monospaced)
        static let scale = Font.system(size: 8, weight: .regular, design: .monospaced)
        static let wordmark = Font.system(size: 16, weight: .heavy).width(.expanded)
        static let legendTracking: CGFloat = 0.9
        static let titleTracking: CGFloat = 1.6
    }

    // MARK: Spacing (4-pt rhythm, with 2 for hairline details)
    enum Space {
        static let hair: CGFloat = 2
        static let xs: CGFloat = 4
        static let sm: CGFloat = 6
        static let md: CGFloat = 8
        static let lg: CGFloat = 12
        static let xl: CGFloat = 16
        static let xxl: CGFloat = 24
    }

    // MARK: Geometry
    enum Radius {
        /// Hardware is machined, not pillowy: radii stay small.
        static let module: CGFloat = 3
        static let key: CGFloat = 2.5
        static let display: CGFloat = 2
        static let well: CGFloat = 3
    }

    enum Metrics {
        static let navWidth: CGFloat = 78
        static let masterWidth: CGFloat = 244
        static let moduleHeader: CGFloat = 34
        static let rackColumnMin: CGFloat = 380
        static let transportHeight: CGFloat = 50
        static let keyHeight: CGFloat = 22
        static let lamp: CGFloat = 6
    }

    // MARK: Motion
    enum Motion {
        static let lamp = Animation.easeOut(duration: 0.16)
        static let panel = Animation.snappy(duration: 0.22)
        static let needle = Animation.interactiveSpring(response: 0.12, dampingFraction: 0.9)
    }

    // MARK: Gradients
    enum Gradients {
        static let faceplate = LinearGradient(colors: [Palette.faceplateTop, Palette.faceplate, Palette.faceplateBottom],
                                              startPoint: .top, endPoint: .bottom)
        static let header = LinearGradient(colors: [Palette.headerTop, Palette.headerBottom],
                                           startPoint: .top, endPoint: .bottom)
        static let glass = LinearGradient(colors: [Palette.glassTop, Palette.glassBottom],
                                          startPoint: .top, endPoint: .bottom)
        static let key = LinearGradient(colors: [Palette.keyTop, Palette.keyBottom],
                                        startPoint: .top, endPoint: .bottom)
        static let keyPressed = LinearGradient(colors: [Palette.keyBottom, Palette.keyTop.opacity(0.85)],
                                               startPoint: .top, endPoint: .bottom)
        static let skirt = LinearGradient(colors: [Color(hex: 0x3A3C40), Palette.skirt, Color(hex: 0x0E0F10)],
                                          startPoint: .top, endPoint: .bottom)
        /// Spun-aluminium highlight: light catches the cap twice as it turns.
        static let alloyCap = AngularGradient(colors: [Palette.alloyLight, Palette.alloyMid, Palette.alloyDark,
                                                       Palette.alloyMid, Palette.alloyLight, Palette.alloyMid,
                                                       Palette.alloyDark, Palette.alloyMid, Palette.alloyLight],
                                              center: .center)
        static let faderCap = LinearGradient(colors: [Color(hex: 0x5A5E64), Color(hex: 0x2C2E32), Color(hex: 0x45484D),
                                                      Color(hex: 0x24262A)],
                                             startPoint: .top, endPoint: .bottom)
    }

    // MARK: Meter scale
    enum Meter {
        static let floorDB: Double = -60
        static let yellowDB: Double = -18
        static let redDB: Double = -6
        static func color(forDB db: Double) -> Color {
            db >= redDB ? Palette.meterRed : (db >= yellowDB ? Palette.meterYellow : Palette.meterGreen)
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF)/255,
                  green: Double((hex >> 8) & 0xFF)/255,
                  blue: Double(hex & 0xFF)/255,
                  opacity: opacity)
    }
}

/// Brushed-metal grain rendered once and tiled, so faceplates carry texture
/// without per-frame drawing cost.
enum BrushedGrain {
    static let image: Image = {
        let width = 512, height = 128
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return Image(systemName: "square") }
        var seed: UInt64 = 0x9E3779B97F4A7C15
        func random() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 33)/Double(1 << 31)
        }
        for _ in 0..<900 {
            let y = CGFloat(random()*Double(height))
            let x = CGFloat(random()*Double(width))
            let length = CGFloat(40 + random()*260)
            let light = random() > 0.5
            let alpha = CGFloat(0.015 + random()*0.04)
            context.setStrokeColor(light ? CGColor(gray: 1, alpha: alpha) : CGColor(gray: 0, alpha: alpha*1.6))
            context.setLineWidth(CGFloat(0.5 + random()*0.7))
            context.move(to: CGPoint(x: x, y: y))
            context.addLine(to: CGPoint(x: x+length, y: y))
            context.strokePath()
            // wrap so the tile seams vanish
            if x+length > CGFloat(width) {
                context.move(to: CGPoint(x: x-CGFloat(width), y: y))
                context.addLine(to: CGPoint(x: x+length-CGFloat(width), y: y))
                context.strokePath()
            }
        }
        guard let cg = context.makeImage() else { return Image(systemName: "square") }
        return Image(decorative: cg, scale: 2)
    }()
}
