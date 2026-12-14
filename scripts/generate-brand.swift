import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Deterministic vector artwork. No downloaded assets or external dependencies.
let output = URL(fileURLWithPath: CommandLine.arguments[1],isDirectory: true)
let fm = FileManager.default
let iconset = output.appendingPathComponent("WaveEQ.iconset",isDirectory: true)
try fm.createDirectory(at: iconset,withIntermediateDirectories: true)

func rgb(_ hex: UInt32,_ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16)&255)/255,green: CGFloat((hex >> 8)&255)/255,blue: CGFloat(hex&255)/255,alpha: alpha)
}
func rounded(_ r: CGRect,_ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: r,cornerWidth: radius,cornerHeight: radius,transform: nil)
}
func fill(_ c: CGContext,_ path: CGPath,_ color: CGColor) {
    c.setFillColor(color); c.addPath(path); c.fillPath()
}
func gradient(_ c: CGContext,_ path: CGPath,_ colors: [CGColor],_ top: CGFloat,_ bottom: CGFloat) {
    c.saveGState(); c.addPath(path); c.clip()
    if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),colors: colors as CFArray,locations: nil) {
        c.drawLinearGradient(g,start: CGPoint(x: 0,y: top),end: CGPoint(x: 0,y: bottom),options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
    }
    c.restoreGState()
}
func mark(_ c: CGContext, color: CGColor) {
    // Five machined vertical signal bars: asymmetric W silhouette.
    let heights: [CGFloat] = [330,190,430,190,330]
    for (i,h) in heights.enumerated() {
        fill(c,rounded(CGRect(x: 253+CGFloat(i)*111,y: 512-h/2,width: 74,height: h),35),color)
    }
}
func render(_ size: Int, template: Bool = false) throws -> CGImage {
    guard let c = CGContext(data: nil,width: size,height: size,bitsPerComponent: 8,bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        throw CocoaError(.fileWriteUnknown)
    }
    c.scaleBy(x: CGFloat(size)/1024,y: CGFloat(size)/1024)
    if template {
        c.translateBy(x: -256,y: -256); c.scaleBy(x: 1.5,y: 1.5)
        mark(c,color: rgb(0x000000))
    } else {
        let shell = rounded(CGRect(x: 92,y: 92,width: 840,height: 840),184)
        c.saveGState(); c.setShadow(offset: CGSize(width: 0,height: -12),blur: 22,color: rgb(0x000000,0.45))
        fill(c,shell,rgb(0x181a1c)); c.restoreGState()
        gradient(c,shell,[rgb(0x777b80),rgb(0x36393d),rgb(0x1b1d20)],932,92)
        let plate = rounded(CGRect(x: 118,y: 118,width: 788,height: 788),158)
        gradient(c,plate,[rgb(0x3c4045),rgb(0x24272b),rgb(0x1e2023)],906,118)
        let well = rounded(CGRect(x: 172,y: 172,width: 680,height: 680),120)
        fill(c,well,rgb(0x090a0b))
        let glass = rounded(CGRect(x: 184,y: 184,width: 656,height: 656),108)
        gradient(c,glass,[rgb(0x211a12),rgb(0x100e0b),rgb(0x090a0b)],840,184)
        c.saveGState(); c.addPath(glass); c.clip()
        c.setStrokeColor(rgb(0xffa83a,0.07)); c.setLineWidth(3)
        for i in 0...6 {
            let y = CGFloat(245+i*89)
            c.move(to: CGPoint(x: 184,y: y)); c.addLine(to: CGPoint(x: 840,y: y))
        }
        c.strokePath(); c.restoreGState()
        c.saveGState(); c.setShadow(offset: .zero,blur: 18,color: rgb(0xffa83a,0.6))
        mark(c,color: rgb(0xffa83a)); c.restoreGState()
        mark(c,color: rgb(0xffb64e))
    }
    guard let image = c.makeImage() else { throw CocoaError(.fileWriteUnknown) }
    return image
}
func write(_ image: CGImage,_ url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    CGImageDestinationAddImage(dest,image,nil)
    guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
}
for n in [16,32,128,256,512] {
    try write(render(n),iconset.appendingPathComponent("icon_\(n)x\(n).png"))
    try write(render(n*2),iconset.appendingPathComponent("icon_\(n)x\(n)@2x.png"))
}
try write(render(36,template: true),output.appendingPathComponent("WaveEQMenu.png"))
