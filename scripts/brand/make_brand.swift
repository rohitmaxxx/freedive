#!/usr/bin/env swift
// Generate Freedive's brand images from the companion mark geometry, so the
// logo, the social card and the app icon (app/scripts/make_icon.swift) never
// drift apart. Colours are the "Depth" tokens in docs/design/design-system.md.
//
//   swift scripts/brand/make_brand.swift            # from the repository root
//
// Writes: assets/freedive-logo-{light,dark}.png, docs/assets/freedive-logo-{light,dark}.png,
//         docs/og.png (1200x630) and assets/freedive-mark.png (512x512).
import AppKit
import CoreGraphics
import CoreText
import Foundation

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
            components: [CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, alpha])!
}
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

/// Bitmap context with a top-left origin.
func canvas(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    ctx.translateBy(x: 0, y: CGFloat(h))
    ctx.scaleBy(x: 1, y: -1)
    draw(ctx)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

/// The companion mark in a square of side `size` at `origin` (top-left).
func drawMark(_ ctx: CGContext, origin: CGPoint, size: CGFloat, rim: CGFloat = 0.85) {
    let k = size / 28
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * k, y: origin.y + y * k) }
    let path = CGMutablePath()
    path.move(to: pt(3, 3))
    path.addLine(to: pt(18.43, 7.34))
    path.addArc(center: pt(16, 16), radius: 9 * k, startAngle: atan2(7.34 - 16, 18.43 - 16),
                endAngle: atan2(18.43 - 16, 7.34 - 16), clockwise: false)
    path.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: size * 0.03), blur: size * 0.08, color: color(0x06121C, 0.35))
    ctx.addPath(path)
    ctx.setFillColor(color(0x0E8A97))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let g = CGGradient(colorsSpace: cs, colors: [color(0x9BF1EC), color(0x3CCFD0), color(0x0E8A97), color(0x0A6B78)] as CFArray,
                       locations: [0, 0.35, 0.75, 1])!
    ctx.drawLinearGradient(g, start: pt(3, 3), end: pt(23, 25), options: [])
    let spot = CGGradient(colorsSpace: cs, colors: [color(0xFFFFFF, 0.6), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(spot, startCenter: pt(13, 13), startRadius: 0, endCenter: pt(13, 13), endRadius: 4.8 * k, options: [])
    ctx.setFillColor(color(0xFFFFFF, 0.85))
    ctx.fillEllipse(in: CGRect(x: pt(19.5, 11.5).x - 1.3 * k, y: pt(19.5, 11.5).y - 1.3 * k, width: 2.6 * k, height: 2.6 * k))
    ctx.restoreGState()
    ctx.addPath(path)
    ctx.setStrokeColor(color(0xFFFFFF, rim))
    ctx.setLineWidth(max(1, size * 0.03))
    ctx.strokePath()
}

/// Text in SF Pro Rounded (falls back to the system font), baseline at `at`.
func drawText(_ ctx: CGContext, _ s: String, at: CGPoint, size: CGFloat, weight: NSFont.Weight, hex: UInt32, alpha: CGFloat = 1) -> CGFloat {
    var font = NSFont.systemFont(ofSize: size, weight: weight)
    if let d = font.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: d, size: size) { font = f }
    let attr = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: NSColor(cgColor: color(hex, alpha))!,
                                                          .kern: -size * 0.02])
    let line = CTLineCreateWithAttributedString(attr)
    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    ctx.textPosition = at
    CTLineDraw(line, ctx)
    ctx.restoreGState()
    return CTLineGetTypographicBounds(line, nil, nil, nil)
}

func write(_ data: Data, _ path: String) throws {
    let url = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
    print("wrote \(path)")
}

// Logo lockups: mark + wordmark, transparent background. "light" is for light
// backgrounds (navy ink), "dark" for dark backgrounds (white ink).
for (name, ink) in [("light", UInt32(0x0B1B2B)), ("dark", UInt32(0xFFFFFF))] {
    let png = canvas(930, 320) { ctx in
        drawMark(ctx, origin: CGPoint(x: 40, y: 40), size: 240)
        _ = drawText(ctx, "Freedive", at: CGPoint(x: 310, y: 222), size: 150, weight: .bold, hex: ink)
    }
    try write(png, "assets/freedive-logo-\(name).png")
    try write(png, "docs/assets/freedive-logo-\(name).png")
}

// The mark alone.
try write(canvas(512, 512) { ctx in drawMark(ctx, origin: CGPoint(x: 16, y: 16), size: 480) }, "assets/freedive-mark.png")

// Social card (Open Graph): depth gradient, light shafts, mark, name, line.
let og = canvas(1200, 630) { ctx in
    let bg = CGGradient(colorsSpace: cs, colors: [color(0x1C8A9C), color(0x0D4F66), color(0x082A3D), color(0x06121C)] as CFArray,
                        locations: [0, 0.35, 0.7, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 600, y: 0), end: CGPoint(x: 600, y: 630), options: [])
    for (x, w) in [(90.0, 60.0), (360, 90), (700, 55), (960, 80)] {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x + w, y: 0))
        p.addLine(to: CGPoint(x: x + w + 140, y: 630)); p.addLine(to: CGPoint(x: x + 80, y: 630)); p.closeSubpath()
        ctx.saveGState(); ctx.addPath(p); ctx.clip()
        let r = CGGradient(colorsSpace: cs, colors: [color(0xFFFFFF, 0.13), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(r, start: CGPoint(x: x, y: 0), end: CGPoint(x: x, y: 560), options: [])
        ctx.restoreGState()
    }
    for (x, y, r) in [(1040.0, 150.0, 16.0), (1085, 100, 9), (1010, 80, 6), (160, 520, 11)] {
        let rect = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
        ctx.setFillColor(color(0xFFFFFF, 0.08)); ctx.fillEllipse(in: rect)
        ctx.setStrokeColor(color(0xFFFFFF, 0.5)); ctx.setLineWidth(2); ctx.strokeEllipse(in: rect)
    }
    drawMark(ctx, origin: CGPoint(x: 96, y: 170), size: 250)
    _ = drawText(ctx, "Freedive", at: CGPoint(x: 380, y: 330), size: 130, weight: .bold, hex: 0xFFFFFF)
    _ = drawText(ctx, "Say it. Freedive sees your screen and does it.", at: CGPoint(x: 386, y: 400), size: 34, weight: .medium,
                 hex: 0xD9F1F4)
    _ = drawText(ctx, "Open source  ·  any model  ·  Mac, Windows, Linux", at: CGPoint(x: 386, y: 452), size: 26, weight: .regular,
                 hex: 0xA9DFE6)
}
try write(og, "docs/og.png")
