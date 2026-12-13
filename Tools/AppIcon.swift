import AppKit

// The icon is drawn locally at each native resolution, including Retina sizes.
func icon(pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = graphics
    let scale = CGFloat(pixels) / 1024
    graphics.cgContext.scaleBy(x: scale, y: scale)
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    let dark = NSColor(srgbRed: 0.02, green: 0.23, blue: 0.22, alpha: 1)
    let light = NSColor(srgbRed: 0.10, green: 0.58, blue: 0.43, alpha: 1)
    NSGradient(starting: dark, ending: light)!.draw(in: tile, angle: 65)
    NSColor.white.withAlphaComponent(0.22).setStroke()
    tile.lineWidth = 5
    tile.stroke()

    let page = NSBezierPath()
    page.move(to: NSPoint(x: 242, y: 690))
    page.curve(to: NSPoint(x: 486, y: 606), controlPoint1: NSPoint(x: 330, y: 690), controlPoint2: NSPoint(x: 420, y: 666))
    page.line(to: NSPoint(x: 486, y: 267))
    page.curve(to: NSPoint(x: 242, y: 340), controlPoint1: NSPoint(x: 402, y: 326), controlPoint2: NSPoint(x: 350, y: 332))
    page.close()
    NSColor(srgbRed: 1, green: 0.98, blue: 0.88, alpha: 1).setFill()
    page.fill()

    let leaf = NSBezierPath()
    leaf.move(to: NSPoint(x: 536, y: 255))
    leaf.curve(to: NSPoint(x: 801, y: 784), controlPoint1: NSPoint(x: 814, y: 327), controlPoint2: NSPoint(x: 849, y: 530))
    leaf.curve(to: NSPoint(x: 524, y: 349), controlPoint1: NSPoint(x: 538, y: 709), controlPoint2: NSPoint(x: 506, y: 560))
    leaf.curve(to: NSPoint(x: 717, y: 653), controlPoint1: NSPoint(x: 568, y: 474), controlPoint2: NSPoint(x: 646, y: 588))
    leaf.curve(to: NSPoint(x: 536, y: 255), controlPoint1: NSPoint(x: 616, y: 498), controlPoint2: NSPoint(x: 573, y: 370))
    NSGradient(starting: NSColor(srgbRed: 0.47, green: 0.86, blue: 0.57, alpha: 1),
               ending: NSColor(srgbRed: 0.92, green: 1, blue: 0.68, alpha: 1))!.draw(in: leaf, angle: 65)
    return bitmap.representation(using: .png, properties: [:])!
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
for size in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let suffix = factor == 2 ? "@2x" : ""
        let output = folder.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        try icon(pixels: size * factor).write(to: output)
    }
}
