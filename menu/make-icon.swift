// Draws the app icon (a page with text lines and sound waves) as a 1024 px PNG. Run by build.sh.
// Drawn from shapes rather than SF Symbols, whose licence does not allow use in app icons.
import AppKit

let size: CGFloat = 1024
let output = URL(fileURLWithPath: CommandLine.arguments[1])

guard
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
        bitsPerPixel: 0),
    let context = NSGraphicsContext(bitmapImageRep: bitmap)
else {
    FileHandle.standardError.write(Data("cannot create icon bitmap\n".utf8))
    exit(1)
}
NSGraphicsContext.current = context

// Background: the macOS icon grid's rounded square (824 px inside a 1024 px canvas).
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
NSGradient(
    starting: NSColor(calibratedRed: 0.20, green: 0.50, blue: 0.96, alpha: 1),
    ending: NSColor(calibratedRed: 0.09, green: 0.24, blue: 0.62, alpha: 1)
)?.draw(in: tilePath, angle: -90)

// Page with a folded corner.
let page = NSBezierPath()
page.move(to: NSPoint(x: 250, y: 220))
page.line(to: NSPoint(x: 250, y: 800))
page.line(to: NSPoint(x: 520, y: 800))
page.line(to: NSPoint(x: 620, y: 700))
page.line(to: NSPoint(x: 620, y: 220))
page.close()
NSColor.white.setFill()
page.fill()
let fold = NSBezierPath()
fold.move(to: NSPoint(x: 520, y: 800))
fold.line(to: NSPoint(x: 520, y: 700))
fold.line(to: NSPoint(x: 620, y: 700))
fold.close()
NSColor(calibratedWhite: 0.82, alpha: 1).setFill()
fold.fill()

// Text lines on the page.
NSColor(calibratedRed: 0.09, green: 0.24, blue: 0.62, alpha: 0.55).setFill()
for (index, width) in [200, 300, 300, 260, 300, 220].enumerated() {
    let y = 640 - CGFloat(index) * 66
    NSBezierPath(roundedRect: NSRect(x: 300, y: y, width: CGFloat(width), height: 26), xRadius: 13, yRadius: 13)
        .fill()
}

// Sound waves coming off the page.
NSColor.white.setStroke()
for (index, radius) in [90, 160, 230].enumerated() {
    let wave = NSBezierPath()
    wave.appendArc(
        withCenter: NSPoint(x: 600, y: 470), radius: CGFloat(radius), startAngle: -38, endAngle: 38)
    wave.lineWidth = 42
    wave.lineCapStyle = .round
    NSColor(calibratedWhite: 1, alpha: 1 - CGFloat(index) * 0.22).setStroke()
    wave.stroke()
}

NSGraphicsContext.current = nil
guard let png = bitmap.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write(Data("cannot encode icon PNG\n".utf8))
    exit(1)
}
do {
    try png.write(to: output)
} catch {
    FileHandle.standardError.write(Data("cannot write \(output.path): \(error.localizedDescription)\n".utf8))
    exit(1)
}
