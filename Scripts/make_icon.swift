#!/usr/bin/env swift
// Draws the Zikr Break app icon (emerald tile, gold crescent + star).
// Usage: swift Scripts/make_icon.swift <output.png>

import AppKit

guard CommandLine.arguments.count > 1 else {
    fputs("usage: make_icon.swift <output.png>\n", stderr)
    exit(2)
}

let outputPath = CommandLine.arguments[1]
let size: CGFloat = 1024

let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

// Background tile
let tileRect = NSRect(x: 32, y: 32, width: size - 64, height: size - 64)
let tile = NSBezierPath(roundedRect: tileRect, xRadius: 224, yRadius: 224)
let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.078, green: 0.325, blue: 0.176, alpha: 1),
    NSColor(calibratedRed: 0.024, green: 0.137, blue: 0.102, alpha: 1),
])!
gradient.draw(in: tile, angle: -90)

// Gold hairline border
NSColor(calibratedRed: 0.831, green: 0.627, blue: 0.153, alpha: 0.55).setStroke()
let border = NSBezierPath(roundedRect: tileRect.insetBy(dx: 26, dy: 26), xRadius: 198, yRadius: 198)
border.lineWidth = 5
border.stroke()

// Crescent: outer disc minus an offset disc (even-odd fill)
let crescent = NSBezierPath(ovalIn: NSRect(x: 218, y: 214, width: 566, height: 566))
let cutout = NSBezierPath(ovalIn: NSRect(x: 352, y: 258, width: 512, height: 512))
crescent.append(cutout)
crescent.windingRule = .evenOdd
NSColor(calibratedRed: 0.847, green: 0.659, blue: 0.180, alpha: 1).setFill()
crescent.fill()

// Five-point star
func starPath(center: NSPoint, outer: CGFloat, inner: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    let points = 5
    for i in 0..<(points * 2) {
        let radius = i.isMultiple(of: 2) ? outer : inner
        let angle = CGFloat(i) * .pi / CGFloat(points) + .pi / 2
        let point = NSPoint(x: center.x + cos(angle) * radius,
                            y: center.y + sin(angle) * radius)
        if i == 0 { path.move(to: point) } else { path.line(to: point) }
    }
    path.close()
    return path
}

let star = starPath(center: NSPoint(x: 730, y: 716), outer: 96, inner: 38)
NSColor(calibratedRed: 0.847, green: 0.659, blue: 0.180, alpha: 1).setFill()
star.fill()

// Small sparkle accent
let sparkle = starPath(center: NSPoint(x: 292, y: 782), outer: 34, inner: 12)
NSColor(calibratedRed: 0.961, green: 0.941, blue: 0.878, alpha: 0.85).setFill()
sparkle.fill()

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:])
else {
    fputs("failed to render icon\n", stderr)
    exit(1)
}

try png.write(to: URL(fileURLWithPath: outputPath))
print("wrote \(outputPath)")