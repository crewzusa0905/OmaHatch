// Render the square symbol from https://omarchy.org/brand/omarchy-logo.svg
// at each macOS icon size, keeping a transparent margin around the mark.
import AppKit

let args = CommandLine.arguments
guard args.count == 3, let logo = NSImage(contentsOfFile: args[1]) else {
    fatalError("usage: icon.swift LOGO.svg OUT.iconset")
}
try! FileManager.default.createDirectory(atPath: args[2], withIntermediateDirectories: true)
for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let px = CGFloat(points * scale)
    let s = CGContext(data: nil, width: Int(px), height: Int(px), bitsPerComponent: 8,
                      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: s, flipped: false)
    s.interpolationQuality = .high
    logo.draw(in: CGRect(x: 0, y: 0, width: px, height: px).insetBy(dx: px / 16, dy: px / 16))
    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
    try! NSBitmapImageRep(cgImage: s.makeImage()!).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: args[2]).appendingPathComponent(name))
}
