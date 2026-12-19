#!/usr/bin/env swift
// Generate Freedive's macOS AppIcon.icns: the companion mark in deep water.
// Usage: swift app/scripts/make_icon.swift [output.icns]
import AppKit
import CoreGraphics
import Foundation

let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "app/Resources/AppIcon.icns"

func color(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
    CGColor(
        colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        components: [
            CGFloat((hex >> 16) & 0xFF) / 255.0,
            CGFloat((hex >> 8) & 0xFF) / 255.0,
            CGFloat(hex & 0xFF) / 255.0,
            alpha,
        ]
    )!
}

func drawIcon(size px: Int) -> NSBitmapImageRep {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: s, height: s)

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!

    // Flip to top-left origin so DropShape coordinates match SwiftUI directly.
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: 1, y: -1)

    // Standard macOS Big Sur+ icon inset (~9.7% margin, continuous-feel rounded rect).
    let inset = s * (100.0 / 1024.0)
    let box = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
    let radius = box.width * 0.225
    let squircle = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Outer elevation shadow, tinted Abyss.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.018), blur: s * 0.032, color: color(0x06121C, alpha: 0.34))
    ctx.addPath(squircle)
    ctx.setFillColor(color(0x06121C))
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to the squircle for water, light, bubbles and rim.
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // Depth: sunlit lagoon at the surface down to the abyss.
    let bgGrad = CGGradient(
        colorsSpace: cs,
        colors: [color(0x1C8A9C), color(0x0D4F66), color(0x082A3D), color(0x06121C)] as CFArray,
        locations: [0.0, 0.38, 0.72, 1.0]
    )!
    ctx.drawLinearGradient(bgGrad, start: CGPoint(x: box.midX, y: box.minY), end: CGPoint(x: box.midX, y: box.maxY), options: [])

    // Light shafts from the surface.
    for (i, x0) in [0.10, 0.34, 0.58, 0.80].enumerated() {
        let x = box.minX + box.width * CGFloat(x0)
        let w = box.width * CGFloat([0.07, 0.10, 0.06, 0.09][i])
        let shaft = CGMutablePath()
        shaft.move(to: CGPoint(x: x, y: box.minY))
        shaft.addLine(to: CGPoint(x: x + w, y: box.minY))
        shaft.addLine(to: CGPoint(x: x + w + box.width * 0.10, y: box.maxY))
        shaft.addLine(to: CGPoint(x: x + box.width * 0.06, y: box.maxY))
        shaft.closeSubpath()
        ctx.saveGState()
        ctx.addPath(shaft)
        ctx.clip()
        let rayGrad = CGGradient(colorsSpace: cs, colors: [color(0xFFFFFF, alpha: 0.16), color(0xFFFFFF, alpha: 0.0)] as CFArray,
                                 locations: [0.0, 1.0])!
        ctx.drawLinearGradient(rayGrad, start: CGPoint(x: x, y: box.minY), end: CGPoint(x: x, y: box.minY + box.height * 0.85), options: [])
        ctx.restoreGState()
    }

    // Lagoon glow behind the mark.
    let glowGrad = CGGradient(
        colorsSpace: cs,
        colors: [color(0x3CCFD0, alpha: 0.30), color(0x3CCFD0, alpha: 0.08), color(0x3CCFD0, alpha: 0.0)] as CFArray,
        locations: [0.0, 0.45, 1.0]
    )!
    let glowCenter = CGPoint(x: box.midX + box.width * 0.04, y: box.midY + box.height * 0.06)
    ctx.drawRadialGradient(glowGrad, startCenter: glowCenter, startRadius: 0, endCenter: glowCenter,
                           endRadius: box.width * 0.55, options: [])

    // Rising bubbles (skipped at 16 px where they would be noise).
    if px >= 64 {
        let bubbles: [(CGFloat, CGFloat, CGFloat)] = [(0.80, 0.30, 0.040), (0.86, 0.20, 0.024), (0.76, 0.13, 0.016), (0.18, 0.78, 0.026)]
        for (bx, by, br) in bubbles {
            let r = box.width * br
            let rect = CGRect(x: box.minX + box.width * bx - r, y: box.minY + box.height * by - r, width: 2 * r, height: 2 * r)
            ctx.setFillColor(color(0xFFFFFF, alpha: 0.10))
            ctx.fillEllipse(in: rect)
            ctx.setStrokeColor(color(0xFFFFFF, alpha: 0.55))
            ctx.setLineWidth(max(1.0, s * 0.006))
            ctx.strokeEllipse(in: rect)
        }
    }

    // Crisp glass inner rim.
    ctx.addPath(squircle)
    ctx.setStrokeColor(color(0xFFFFFF, alpha: 0.14))
    ctx.setLineWidth(max(1.0, s * 0.008))
    ctx.strokePath()

    // The companion mark: DropShape geometry (28x28 box: tip (3,3), tangent (18.43,7.34), circle (16,16) r=9).
    let dropBoxSize = box.width * 0.66
    let dropOrigin = CGPoint(x: box.midX - dropBoxSize * 0.50, y: box.midY - dropBoxSize * 0.50)
    let k = dropBoxSize / 28.0
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: dropOrigin.x + x * k, y: dropOrigin.y + y * k)
    }
    let dropPath = CGMutablePath()
    dropPath.move(to: pt(3, 3))
    dropPath.addLine(to: pt(18.43, 7.34))
    let c = pt(16, 16)
    let a0 = atan2(7.34 - 16.0, 18.43 - 16.0)
    let a1 = atan2(18.43 - 16.0, 7.34 - 16.0)
    dropPath.addArc(center: c, radius: 9.0 * k, startAngle: a0, endAngle: a1, clockwise: false)
    dropPath.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.02), blur: s * 0.05, color: color(0x02080D, alpha: 0.55))
    ctx.addPath(dropPath)
    ctx.setFillColor(color(0x0E8A97))
    ctx.fillPath()
    ctx.restoreGState()

    // Lagoon pearl fill.
    ctx.saveGState()
    ctx.addPath(dropPath)
    ctx.clip()
    let dropGrad = CGGradient(
        colorsSpace: cs,
        colors: [color(0x9BF1EC), color(0x3CCFD0), color(0x0E8A97), color(0x0A6B78)] as CFArray,
        locations: [0.0, 0.35, 0.75, 1.0]
    )!
    ctx.drawLinearGradient(dropGrad, start: pt(3, 3), end: pt(23, 25), options: [])
    // Sunlit spot and glint.
    let spot = CGGradient(colorsSpace: cs, colors: [color(0xFFFFFF, alpha: 0.60), color(0xFFFFFF, alpha: 0.0)] as CFArray,
                          locations: [0.0, 1.0])!
    ctx.drawRadialGradient(spot, startCenter: pt(13, 13), startRadius: 0, endCenter: pt(13, 13), endRadius: 4.8 * k, options: [])
    ctx.setFillColor(color(0xFFFFFF, alpha: 0.85))
    ctx.fillEllipse(in: CGRect(x: pt(19.5, 11.5).x - 1.3 * k, y: pt(19.5, 11.5).y - 1.3 * k, width: 2.6 * k, height: 2.6 * k))
    ctx.restoreGState()  // unclip drop

    // Crisp edge for legibility at 16 and 32 px.
    ctx.addPath(dropPath)
    ctx.setStrokeColor(color(0xFFFFFF, alpha: 0.85))
    ctx.setLineWidth(max(0.75, s * 0.010))
    ctx.strokePath()

    ctx.restoreGState()  // unclip squircle
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let fm = FileManager.default
let tmpDir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Freedive-\(ProcessInfo.processInfo.processIdentifier).iconset")
try? fm.removeItem(at: tmpDir)
try fm.createDirectory(at: tmpDir, withIntermediateDirectories: true)

// iconset names: icon_<pt>x<pt>.png and the 2x variant with an "@2x" suffix.
let specs: [(String, Int)] = [16, 32, 128, 256, 512].flatMap { pt in
    [1, 2].map { scale in ("icon_\(pt)x\(pt)\(scale == 2 ? "@" + "2x" : "").png", pt * scale) }
}

for (name, px) in specs {
    let rep = drawIcon(size: px)
    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: tmpDir.appendingPathComponent(name))
}

let outURL = URL(fileURLWithPath: outPath)
try fm.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", tmpDir.path, "-o", outURL.path]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(1)
}

// Keep a 512px preview copy only if FREEDIVE_ICON_PREVIEW is set.
if let preview = ProcessInfo.processInfo.environment["FREEDIVE_ICON_PREVIEW"], !preview.isEmpty {
    try? fm.removeItem(atPath: preview)
    try fm.copyItem(at: tmpDir.appendingPathComponent("icon_512x512.png"), to: URL(fileURLWithPath: preview))
}

try? fm.removeItem(at: tmpDir)
print("wrote \(outURL.path)")
