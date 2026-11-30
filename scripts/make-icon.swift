// Draws the app icon (a little devil with a checkmark) into AppIcon.appiconset.
// Run: swift scripts/make-icon.swift
import AppKit

let out = URL(fileURLWithPath: "DisciplineDemon/Assets.xcassets/AppIcon.appiconset")

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024
    func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect { NSRect(x: x * s, y: y * s, width: w * s, height: h * s) }

    // Tile
    let tile = NSBezierPath(roundedRect: r(100, 100, 824, 824), xRadius: 185 * s, yRadius: 185 * s)
    NSGradient(starting: NSColor(red: 0.93, green: 0.27, blue: 0.24, alpha: 1), ending: NSColor(red: 0.62, green: 0.08, blue: 0.16, alpha: 1))!
        .draw(in: tile, angle: -90)

    // Horns
    NSColor(red: 0.20, green: 0.04, blue: 0.08, alpha: 1).setFill()
    for flip in [false, true] {
        let p = NSBezierPath()
        func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: (flip ? 1024 - x : x) * s, y: y * s) }
        p.move(to: pt(300, 700))
        p.curve(to: pt(250, 880), controlPoint1: pt(250, 760), controlPoint2: pt(220, 830))
        p.curve(to: pt(420, 730), controlPoint1: pt(330, 850), controlPoint2: pt(400, 800))
        p.close()
        p.fill()
    }

    // Face
    let face = NSBezierPath(ovalIn: r(262, 220, 500, 520))
    NSColor(white: 1, alpha: 0.96).setFill()
    face.fill()

    // Checkmark
    let check = NSBezierPath()
    check.move(to: NSPoint(x: 380 * s, y: 470 * s))
    check.line(to: NSPoint(x: 480 * s, y: 370 * s))
    check.line(to: NSPoint(x: 660 * s, y: 580 * s))
    check.lineWidth = 64 * s
    check.lineCapStyle = .round
    check.lineJoinStyle = .round
    NSColor(red: 0.75, green: 0.12, blue: 0.18, alpha: 1).setStroke()
    check.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

var images: [String] = []
for pt in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"
        try! draw(pt * scale).write(to: out.appendingPathComponent(name))
        images.append(#"{ "filename" : "\#(name)", "idiom" : "mac", "scale" : "\#(scale)x", "size" : "\#(pt)x\#(pt)" }"#)
    }
}
let json = "{\n  \"images\" : [\n    " + images.joined(separator: ",\n    ") + "\n  ],\n  \"info\" : { \"author\" : \"xcode\", \"version\" : 1 }\n}\n"
try! json.write(to: out.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("wrote \(images.count) icons")
