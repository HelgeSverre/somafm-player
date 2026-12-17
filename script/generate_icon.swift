import AppKit

// Run with swift script/generate_icon.swift from the package root.
let iconset = URL(filePath: ".build/AppIcon.iconset", directoryHint: .isDirectory)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func render(_ pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    let scale = CGFloat(pixels) / 1024
    context.cgContext.scaleBy(x: scale, y: scale)

    let tile = NSBezierPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                            xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 26 * scale
    shadow.shadowOffset = CGSize(width: 0, height: -18 * scale)
    shadow.set()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()

    let orange = NSColor(srgbRed: 1, green: 0.45, blue: 0.31, alpha: 1)
    let red = NSColor(srgbRed: 0.83, green: 0.12, blue: 0.18, alpha: 1)
    NSGradient(starting: orange, ending: red)!.draw(in: tile, angle: -80)
    NSColor.white.withAlphaComponent(0.3).setStroke()
    tile.lineWidth = 3
    tile.stroke()

    let antenna = NSBezierPath()
    antenna.move(to: CGPoint(x: 278, y: 576))
    antenna.line(to: CGPoint(x: 722, y: 762))
    antenna.lineWidth = 44
    antenna.lineCapStyle = .round
    NSColor.white.setStroke()
    antenna.stroke()

    let radio = NSBezierPath(roundedRect: CGRect(x: 214, y: 278, width: 596, height: 352),
                             xRadius: 74, yRadius: 74)
    radio.appendOval(in: CGRect(x: 278, y: 354, width: 200, height: 200))
    for y in [383, 431, 479, 527] {
        radio.appendRoundedRect(CGRect(x: 544, y: y, width: 194, height: 24), xRadius: 12, yRadius: 12)
    }
    radio.windingRule = .evenOdd
    NSColor.white.setFill()
    radio.fill()

    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 1 ? "" : "@2x"
        try render(size * scale).write(to: iconset.appending(path: "icon_\(size)x\(size)\(suffix).png"))
    }
}
let convert = Process()
convert.executableURL = URL(filePath: "/usr/bin/iconutil")
convert.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try convert.run()
convert.waitUntilExit()
exit(convert.terminationStatus)
