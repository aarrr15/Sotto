import AppKit

let destination = URL(fileURLWithPath: ".build/Voice.iconset")
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1,2] {
        let n = points * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current?.cgContext.scaleBy(x: CGFloat(n)/512, y: CGFloat(n)/512)
        let shape = NSBezierPath(roundedRect: NSRect(x: 48,y: 48,width: 416,height: 416), xRadius: 99, yRadius: 99)
        NSGradient(colors: [.init(srgbRed: 0.51, green: 0.32, blue: 1, alpha: 1),
                             .init(srgbRed: 0.25, green: 0.48, blue: 1, alpha: 1),
                             .init(srgbRed: 0.37, green: 0.99, blue: 1, alpha: 1)])!.draw(in: shape, angle: -118)
        let gloss = NSBezierPath(ovalIn: NSRect(x: 91, y: 248, width: 330, height: 209))
        NSGradient(starting: .white.withAlphaComponent(0.69), ending: .clear)!.draw(in: gloss, angle: -82)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.systemBlue.withAlphaComponent(0.45)
        shadow.shadowBlurRadius = 13
        shadow.shadowOffset = NSSize(width: 1, height: -5)
        shadow.set()
        NSColor.white.setFill()
        for (i, h) in [76, 161, 249, 185, 99].enumerated() {
            NSBezierPath(roundedRect: NSRect(x: 124+i*57, y: 256-h/2, width: 36, height: h), xRadius: 18, yRadius: 18).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        let file = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: destination.appendingPathComponent(file))
    }
}

func chunk(_ tag: String, _ data: Data) -> Data {
    var size = UInt32(data.count + 8).bigEndian
    return Data(tag.utf8) + withUnsafeBytes(of: &size) { Data($0) } + data
}
var icons = Data()
for (point, normal, retina) in [(16,"icp4","ic11"),(32,"icp5","ic12"),(128,"ic07","ic13"),(256,"ic08","ic14"),(512,"ic09","ic10")] {
    let file = "icon_\(point)x\(point)"
    icons += chunk(normal, try Data(contentsOf: destination.appendingPathComponent(file + ".png")))
    icons += chunk(retina, try Data(contentsOf: destination.appendingPathComponent(file + "@2x.png")))
}
try chunk("icns", icons).write(to: URL(fileURLWithPath: ".build/Voice.icns"))
