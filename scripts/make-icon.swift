// Draws the app icon (a soft, kind little demon with a tick badge) into AppIcon.appiconset.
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

    func c(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
        NSColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
    }
    func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x * s, y: y * s) }

    // Warm paper tile, like the app's background.
    let tile = NSBezierPath(roundedRect: r(100, 100, 824, 824), xRadius: 185 * s, yRadius: 185 * s)
    NSGradient(starting: c(0xFDF9F3), ending: c(0xF3E8DA))!.draw(in: tile, angle: -90)

    // Soft rounded horns.
    for flip in [false, true] {
        func h(_ x: CGFloat, _ y: CGFloat) -> NSPoint { pt(flip ? 1024 - x : x, y) }
        let horn = NSBezierPath()
        horn.move(to: h(392, 668))
        horn.curve(to: h(350, 800), controlPoint1: h(380, 720), controlPoint2: h(352, 760))
        horn.curve(to: h(462, 698), controlPoint1: h(392, 790), controlPoint2: h(445, 745))
        horn.close()
        horn.lineWidth = 16 * s
        horn.lineJoinStyle = .round
        c(0xD06A55).setFill()
        c(0xD06A55).setStroke()
        horn.fill()
        horn.stroke()
    }

    // A curly tail with a heart at the end, peeking out from behind.
    let tail = NSBezierPath()
    tail.move(to: pt(330, 320))
    tail.curve(to: pt(190, 425), controlPoint1: pt(230, 235), controlPoint2: pt(140, 330))
    tail.lineWidth = 20 * s
    tail.lineCapStyle = .round
    c(0xD06A55).setStroke()
    tail.stroke()
    let heart = NSBezierPath()
    heart.move(to: pt(190, 410))
    heart.curve(to: pt(190, 477), controlPoint1: pt(135, 450), controlPoint2: pt(160, 505))
    heart.curve(to: pt(190, 410), controlPoint1: pt(220, 505), controlPoint2: pt(245, 450))
    heart.close()
    c(0xD06A55).setFill()
    heart.fill()

    // Round peachy face.
    let face = NSBezierPath(ovalIn: r(242, 215, 540, 490))
    NSGradient(starting: c(0xF8BBA3), ending: c(0xF0A086))!.draw(in: face, angle: -90)

    // Happy closed eyes.
    c(0x5B3B34).setStroke()
    for x in [415.0, 609.0] {
        let eye = NSBezierPath()
        eye.appendArc(withCenter: pt(x, 470), radius: 40 * s, startAngle: 20, endAngle: 160)
        eye.lineWidth = 24 * s
        eye.lineCapStyle = .round
        eye.stroke()
    }

    // Rosy cheeks.
    c(0xF27C86, 0.35).setFill()
    NSBezierPath(ovalIn: r(330, 380, 96, 56)).fill()
    NSBezierPath(ovalIn: r(598, 380, 96, 56)).fill()

    // Small smile.
    let smile = NSBezierPath()
    smile.appendArc(withCenter: pt(512, 420), radius: 46 * s, startAngle: 205, endAngle: 335)
    smile.lineWidth = 22 * s
    smile.lineCapStyle = .round
    c(0x5B3B34).setStroke()
    smile.stroke()

    // Sage tick badge.
    let badge = NSBezierPath(ovalIn: r(632, 190, 200, 200))
    c(0x86BB91).setFill()
    badge.fill()
    badge.lineWidth = 22 * s
    c(0xFDF9F3).setStroke()
    badge.stroke()
    let tick = NSBezierPath()
    tick.move(to: pt(683, 292))
    tick.line(to: pt(717, 255))
    tick.line(to: pt(782, 330))
    tick.lineWidth = 28 * s
    tick.lineCapStyle = .round
    tick.lineJoinStyle = .round
    NSColor.white.setStroke()
    tick.stroke()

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
