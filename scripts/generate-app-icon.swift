#!/usr/bin/env swift

import AppKit
import CoreGraphics
import Foundation

let outputDirectory = URL(
    fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Assets",
    isDirectory: true
)
let iconset = outputDirectory.appending(
    path: "AppIcon.iconset",
    directoryHint: .isDirectory
)
let fileManager = FileManager.default
try fileManager.createDirectory(
    at: outputDirectory,
    withIntermediateDirectories: true
)
if fileManager.fileExists(atPath: iconset.path) {
    try fileManager.removeItem(at: iconset)
}
try fileManager.createDirectory(at: iconset, withIntermediateDirectories: true)

let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func cgColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(colorSpace: colorSpace, components: [r, g, b, alpha])!
}

func squirclePath(in rect: CGRect, radius: CGFloat) -> CGPath {
    // Continuous-style superellipse approximation for macOS Big Sur / Sequoia icon shape
    let path = CGMutablePath()
    let minX = rect.minX, maxX = rect.maxX
    let minY = rect.minY, maxY = rect.maxY
    let r = min(radius, min(rect.width, rect.height) * 0.46)
    let k: CGFloat = 0.62 // continuous curvature pull

    path.move(to: CGPoint(x: minX + r, y: minY))
    path.addLine(to: CGPoint(x: maxX - r, y: minY))
    path.addCurve(
        to: CGPoint(x: maxX, y: minY + r),
        control1: CGPoint(x: maxX - r * (1 - k), y: minY),
        control2: CGPoint(x: maxX, y: minY + r * (1 - k))
    )
    path.addLine(to: CGPoint(x: maxX, y: maxY - r))
    path.addCurve(
        to: CGPoint(x: maxX - r, y: maxY),
        control1: CGPoint(x: maxX, y: maxY - r * (1 - k)),
        control2: CGPoint(x: maxX - r * (1 - k), y: maxY)
    )
    path.addLine(to: CGPoint(x: minX + r, y: maxY))
    path.addCurve(
        to: CGPoint(x: minX, y: maxY - r),
        control1: CGPoint(x: minX + r * (1 - k), y: maxY),
        control2: CGPoint(x: minX, y: maxY - r * (1 - k))
    )
    path.addLine(to: CGPoint(x: minX, y: minY + r))
    path.addCurve(
        to: CGPoint(x: minX + r, y: minY),
        control1: CGPoint(x: minX, y: minY + r * (1 - k)),
        control2: CGPoint(x: minX + r * (1 - k), y: minY)
    )
    path.closeSubpath()
    return path
}

func fillLinearGradient(
    _ ctx: CGContext,
    path: CGPath,
    colors: [CGColor],
    locations: [CGFloat],
    start: CGPoint,
    end: CGPoint
) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    if let gradient = CGGradient(
        colorsSpace: colorSpace,
        colors: colors as CFArray,
        locations: locations
    ) {
        ctx.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.restoreGState()
}

func fillRadialGlow(
    _ ctx: CGContext,
    clipPath: CGPath,
    center: CGPoint,
    radius: CGFloat,
    innerColor: CGColor,
    outerColor: CGColor
) {
    ctx.saveGState()
    ctx.addPath(clipPath)
    ctx.clip()
    if let gradient = CGGradient(
        colorsSpace: colorSpace,
        colors: [innerColor, outerColor] as CFArray,
        locations: [0.0, 1.0]
    ) {
        ctx.drawRadialGradient(
            gradient,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: radius,
            options: []
        )
    }
    ctx.restoreGState()
}

func drawRoundedPill(
    _ ctx: CGContext,
    rect: CGRect,
    radius: CGFloat,
    fill: CGColor,
    stroke: CGColor? = nil,
    lineWidth: CGFloat = 0
) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setFillColor(fill)
    ctx.fillPath()
    if let stroke, lineWidth > 0 {
        ctx.addPath(path)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }
    ctx.restoreGState()
}

func drawIcon(in ctx: CGContext) {
    ctx.clear(CGRect(x: 0, y: 0, width: 1024, height: 1024))

    // 1. Outer macOS squircle with subtle Dock shadow
    let baseRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let baseSquircle = squirclePath(in: baseRect, radius: 192)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -20),
        blur: 36,
        color: cgColor(0x000000, alpha: 0.44)
    )
    ctx.addPath(baseSquircle)
    ctx.setFillColor(cgColor(0x0A0F1A))
    ctx.fillPath()
    ctx.restoreGState()

    // Base rich midnight-obsidian surface gradient (top-left lit to deep slate bottom-right)
    fillLinearGradient(
        ctx,
        path: baseSquircle,
        colors: [
            cgColor(0x18253C),
            cgColor(0x0F1728),
            cgColor(0x090D16),
        ],
        locations: [0.0, 0.52, 1.0],
        start: CGPoint(x: 180, y: 920),
        end: CGPoint(x: 860, y: 100)
    )

    // Ambient studio glows inside squircle
    fillRadialGlow(
        ctx,
        clipPath: baseSquircle,
        center: CGPoint(x: 650, y: 470),
        radius: 420,
        innerColor: cgColor(0x14D9C4, alpha: 0.24),
        outerColor: cgColor(0x14D9C4, alpha: 0.0)
    )
    fillRadialGlow(
        ctx,
        clipPath: baseSquircle,
        center: CGPoint(x: 280, y: 720),
        radius: 360,
        innerColor: cgColor(0x38BDF8, alpha: 0.18),
        outerColor: cgColor(0x38BDF8, alpha: 0.0)
    )

    // Subtle subtle architectural grid lines inside background
    ctx.saveGState()
    ctx.addPath(baseSquircle)
    ctx.clip()
    ctx.setStrokeColor(cgColor(0xFFFFFF, alpha: 0.028))
    ctx.setLineWidth(2)
    for step in stride(from: 180, through: 860, by: 68) {
        ctx.move(to: CGPoint(x: CGFloat(step), y: 100))
        ctx.addLine(to: CGPoint(x: CGFloat(step), y: 924))
        ctx.move(to: CGPoint(x: 100, y: CGFloat(step)))
        ctx.addLine(to: CGPoint(x: 924, y: CGFloat(step)))
    }
    ctx.strokePath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.translateBy(x: 0, y: 20)

    // 2. Floating Frosted Glass HUD Telemetry Card (left-back layer)
    let hudRect = CGRect(x: 164, y: 318, width: 356, height: 420)
    let hudPath = squirclePath(in: hudRect, radius: 56)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -16),
        blur: 28,
        color: cgColor(0x000000, alpha: 0.42)
    )
    fillLinearGradient(
        ctx,
        path: hudPath,
        colors: [
            cgColor(0x273854, alpha: 0.88),
            cgColor(0x182338, alpha: 0.92),
        ],
        locations: [0.0, 1.0],
        start: CGPoint(x: hudRect.minX, y: hudRect.maxY),
        end: CGPoint(x: hudRect.maxX, y: hudRect.minY)
    )
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(hudPath)
    ctx.setStrokeColor(cgColor(0x8BE9FD, alpha: 0.28))
    ctx.setLineWidth(4)
    ctx.strokePath()
    ctx.restoreGState()

    // HUD Header: LIVE green pulse dot + pill
    drawRoundedPill(
        ctx,
        rect: CGRect(x: 204, y: 662, width: 108, height: 34),
        radius: 17,
        fill: cgColor(0x10B981, alpha: 0.20),
        stroke: cgColor(0x10B981, alpha: 0.55),
        lineWidth: 2
    )
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 10, color: cgColor(0x34D399, alpha: 0.85))
    ctx.setFillColor(cgColor(0x34D399))
    ctx.fillEllipse(in: CGRect(x: 220, y: 671, width: 16, height: 16))
    ctx.restoreGState()
    drawRoundedPill(
        ctx,
        rect: CGRect(x: 246, y: 673, width: 48, height: 12),
        radius: 6,
        fill: cgColor(0xA7F3D0, alpha: 0.90)
    )

    // HUD Telemetry Spark Bars (clean glowing metric rails)
    // Track 1 (Cyan Token gauge)
    drawRoundedPill(ctx, rect: CGRect(x: 204, y: 598, width: 236, height: 18), radius: 9, fill: cgColor(0xFFFFFF, alpha: 0.08))
    let bar1 = CGPath(roundedRect: CGRect(x: 204, y: 598, width: 176, height: 18), cornerWidth: 9, cornerHeight: 9, transform: nil)
    fillLinearGradient(
        ctx,
        path: bar1,
        colors: [cgColor(0x22D3EE), cgColor(0x14B8A6)],
        locations: [0, 1],
        start: CGPoint(x: 204, y: 607),
        end: CGPoint(x: 380, y: 607)
    )

    // Track 2 (Amber Context gauge)
    drawRoundedPill(ctx, rect: CGRect(x: 204, y: 544, width: 236, height: 18), radius: 9, fill: cgColor(0xFFFFFF, alpha: 0.08))
    let bar2 = CGPath(roundedRect: CGRect(x: 204, y: 544, width: 132, height: 18), cornerWidth: 9, cornerHeight: 9, transform: nil)
    fillLinearGradient(
        ctx,
        path: bar2,
        colors: [cgColor(0xFBBF24), cgColor(0xF59E0B)],
        locations: [0, 1],
        start: CGPoint(x: 204, y: 553),
        end: CGPoint(x: 336, y: 553)
    )

    // Mini 5-bar pulse chart inside HUD card
    let barHeights: [CGFloat] = [44, 72, 56, 98, 84]
    for (idx, h) in barHeights.enumerated() {
        let bx = CGFloat(208 + idx * 38)
        let by: CGFloat = 374
        let isPeak = idx == 3
        let barPath = CGPath(roundedRect: CGRect(x: bx, y: by, width: 24, height: h), cornerWidth: 8, cornerHeight: 8, transform: nil)
        fillLinearGradient(
            ctx,
            path: barPath,
            colors: isPeak
                ? [cgColor(0x38BDF8), cgColor(0x2DD4BF)]
                : [cgColor(0x94A3B8, alpha: 0.42), cgColor(0x64748B, alpha: 0.24)],
            locations: [0, 1],
            start: CGPoint(x: bx, y: by + h),
            end: CGPoint(x: bx, y: by)
        )
    }

    // 3. Foreground Hero: Dimensional Cyber-Neko Companion (right-center)
    let nekoCenterX: CGFloat = 626
    let headRect = CGRect(x: nekoCenterX - 218, y: 256, width: 436, height: 396)

    // Grounded ambient shadow beneath companion
    ctx.saveGState()
    ctx.setFillColor(cgColor(0x030712, alpha: 0.55))
    ctx.fillEllipse(in: CGRect(x: nekoCenterX - 180, y: 186, width: 360, height: 54))
    ctx.restoreGState()

    // Sculpted Cat Ears (Left & Right)
    func earPath(side: CGFloat) -> (outer: CGPath, inner: CGPath) {
        let outer = CGMutablePath()
        let baseCenter = nekoCenterX + side * 126
        outer.move(to: CGPoint(x: baseCenter - side * 74, y: 604))
        outer.addQuadCurve(
            to: CGPoint(x: baseCenter + side * 44, y: 786),
            control: CGPoint(x: baseCenter - side * 38, y: 760)
        )
        outer.addQuadCurve(
            to: CGPoint(x: baseCenter + side * 86, y: 572),
            control: CGPoint(x: baseCenter + side * 90, y: 710)
        )
        outer.closeSubpath()

        let inner = CGMutablePath()
        inner.move(to: CGPoint(x: baseCenter - side * 40, y: 616))
        inner.addQuadCurve(
            to: CGPoint(x: baseCenter + side * 36, y: 742),
            control: CGPoint(x: baseCenter - side * 16, y: 720)
        )
        inner.addQuadCurve(
            to: CGPoint(x: baseCenter + side * 62, y: 598),
            control: CGPoint(x: baseCenter + side * 64, y: 686)
        )
        inner.closeSubpath()
        return (outer, inner)
    }

    for side in [-1.0, 1.0] as [CGFloat] {
        let ear = earPath(side: side)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 20, color: cgColor(0x000000, alpha: 0.45))
        fillLinearGradient(
            ctx,
            path: ear.outer,
            colors: [cgColor(0x334155), cgColor(0x1E293B), cgColor(0x0F172A)],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: nekoCenterX, y: 790),
            end: CGPoint(x: nekoCenterX, y: 560)
        )
        ctx.restoreGState()

        fillLinearGradient(
            ctx,
            path: ear.inner,
            colors: [cgColor(0x22D3EE), cgColor(0x0D9488)],
            locations: [0.0, 1.0],
            start: CGPoint(x: nekoCenterX, y: 750),
            end: CGPoint(x: nekoCenterX, y: 595)
        )
    }

    // Companion Head Shell (sleek tactile ceramic/titanium squircle)
    let headPath = squirclePath(in: headRect, radius: 132)
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: -10, height: -22),
        blur: 36,
        color: cgColor(0x000000, alpha: 0.55)
    )
    fillLinearGradient(
        ctx,
        path: headPath,
        colors: [
            cgColor(0x3B4C66),
            cgColor(0x222E42),
            cgColor(0x131B2B),
        ],
        locations: [0.0, 0.48, 1.0],
        start: CGPoint(x: headRect.minX + 60, y: headRect.maxY),
        end: CGPoint(x: headRect.maxX, y: headRect.minY)
    )
    ctx.restoreGState()

    // Rim light on companion head
    ctx.saveGState()
    ctx.addPath(headPath)
    ctx.setStrokeColor(cgColor(0x7DD3FC, alpha: 0.36))
    ctx.setLineWidth(5)
    ctx.strokePath()
    ctx.restoreGState()

    // Glossy OLED Visor Face Screen
    let visorRect = CGRect(x: nekoCenterX - 166, y: 332, width: 332, height: 224)
    let visorPath = squirclePath(in: visorRect, radius: 74)
    fillLinearGradient(
        ctx,
        path: visorPath,
        colors: [
            cgColor(0x090E18),
            cgColor(0x05080F),
        ],
        locations: [0.0, 1.0],
        start: CGPoint(x: visorRect.midX, y: visorRect.maxY),
        end: CGPoint(x: visorRect.midX, y: visorRect.minY)
    )
    ctx.saveGState()
    ctx.addPath(visorPath)
    ctx.setStrokeColor(cgColor(0x22D3EE, alpha: 0.42))
    ctx.setLineWidth(3.5)
    ctx.strokePath()
    ctx.restoreGState()

    // Subtle glass reflection diagonal across OLED visor
    ctx.saveGState()
    ctx.addPath(visorPath)
    ctx.clip()
    let sheen = CGMutablePath()
    sheen.move(to: CGPoint(x: visorRect.minX - 20, y: visorRect.maxY + 10))
    sheen.addLine(to: CGPoint(x: visorRect.minX + 150, y: visorRect.maxY + 10))
    sheen.addLine(to: CGPoint(x: visorRect.minX + 40, y: visorRect.minY - 10))
    sheen.addLine(to: CGPoint(x: visorRect.minX - 60, y: visorRect.minY - 10))
    sheen.closeSubpath()
    ctx.addPath(sheen)
    ctx.setFillColor(cgColor(0xFFFFFF, alpha: 0.055))
    ctx.fillPath()
    ctx.restoreGState()

    // Glowing Pixel-Rounded Expressive Eyes inside Visor
    for eyeX in [nekoCenterX - 102, nekoCenterX + 42] {
        let eyeRect = CGRect(x: eyeX, y: 426, width: 60, height: 70)
        let eyePath = CGPath(roundedRect: eyeRect, cornerWidth: 20, cornerHeight: 20, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 22, color: cgColor(0x22D3EE, alpha: 0.90))
        fillLinearGradient(
            ctx,
            path: eyePath,
            colors: [cgColor(0x67E8F9), cgColor(0x14B8A6)],
            locations: [0.0, 1.0],
            start: CGPoint(x: eyeRect.midX, y: eyeRect.maxY),
            end: CGPoint(x: eyeRect.midX, y: eyeRect.minY)
        )
        ctx.restoreGState()

        // Crisp white eye catchlight
        ctx.setFillColor(cgColor(0xFFFFFF, alpha: 0.92))
        ctx.fillEllipse(in: CGRect(x: eyeX + 12, y: 468, width: 16, height: 16))
    }

    // Warm rosy pixel cheek accents & charming cat `:3` smile
    for cheekX in [nekoCenterX - 126, nekoCenterX + 98] {
        drawRoundedPill(
            ctx,
            rect: CGRect(x: cheekX, y: 396, width: 28, height: 12),
            radius: 6,
            fill: cgColor(0xFB7185, alpha: 0.65)
        )
    }

    ctx.saveGState()
    ctx.setStrokeColor(cgColor(0x5EEAD4, alpha: 0.95))
    ctx.setLineWidth(9)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    let smile = CGMutablePath()
    smile.move(to: CGPoint(x: nekoCenterX - 30, y: 398))
    smile.addQuadCurve(
        to: CGPoint(x: nekoCenterX, y: 404),
        control: CGPoint(x: nekoCenterX - 15, y: 380)
    )
    smile.addQuadCurve(
        to: CGPoint(x: nekoCenterX + 30, y: 398),
        control: CGPoint(x: nekoCenterX + 15, y: 380)
    )
    ctx.addPath(smile)
    ctx.strokePath()
    ctx.restoreGState()

    // Cute Paws resting on bottom holographic deck
    for pawX in [nekoCenterX - 134, nekoCenterX + 58] {
        let pawRect = CGRect(x: pawX, y: 214, width: 76, height: 54)
        let pawPath = squirclePath(in: pawRect, radius: 24)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 12, color: cgColor(0x000000, alpha: 0.45))
        fillLinearGradient(
            ctx,
            path: pawPath,
            colors: [cgColor(0x334155), cgColor(0x1E293B)],
            locations: [0, 1],
            start: CGPoint(x: pawRect.midX, y: pawRect.maxY),
            end: CGPoint(x: pawRect.midX, y: pawRect.minY)
        )
        ctx.restoreGState()
    }

    // Floating Holographic Code Badge `>_` at bottom-center
    let deckRect = CGRect(x: nekoCenterX - 64, y: 184, width: 128, height: 56)
    drawRoundedPill(
        ctx,
        rect: deckRect,
        radius: 18,
        fill: cgColor(0x0D9488, alpha: 0.24),
        stroke: cgColor(0x2DD4BF, alpha: 0.72),
        lineWidth: 3
    )
    ctx.saveGState()
    ctx.setStrokeColor(cgColor(0x99F6E4))
    ctx.setLineWidth(7)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    // '>' chevron
    ctx.move(to: CGPoint(x: nekoCenterX - 30, y: 223))
    ctx.addLine(to: CGPoint(x: nekoCenterX - 14, y: 212))
    ctx.addLine(to: CGPoint(x: nekoCenterX - 30, y: 201))
    // '_' cursor
    ctx.move(to: CGPoint(x: nekoCenterX + 2, y: 201))
    ctx.addLine(to: CGPoint(x: nekoCenterX + 28, y: 201))
    ctx.strokePath()
    ctx.restoreGState()

    ctx.restoreGState() // end vertical balance shift

    // 4. Outer Squircle Glass Specular Rim
    ctx.saveGState()
    ctx.addPath(baseSquircle)
    ctx.clip()
    ctx.addPath(baseSquircle)
    ctx.setStrokeColor(cgColor(0xFFFFFF, alpha: 0.17))
    ctx.setLineWidth(6)
    ctx.strokePath()
    ctx.restoreGState()
}

func pngData(size: Int) throws -> Data {
    guard let representation = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw CocoaError(.fileWriteUnknown)
    }
    NSGraphicsContext.saveGraphicsState()
    guard let context = NSGraphicsContext(bitmapImageRep: representation) else {
        NSGraphicsContext.restoreGraphicsState()
        throw CocoaError(.fileWriteUnknown)
    }
    NSGraphicsContext.current = context
    let cg = context.cgContext
    cg.interpolationQuality = .high
    cg.scaleBy(x: CGFloat(size) / 1024.0, y: CGFloat(size) / 1024.0)
    drawIcon(in: cg)
    context.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    guard let data = representation.representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    return data
}

let variants: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]
for (name, size) in variants {
    try pngData(size: size).write(to: iconset.appending(path: name))
}
try pngData(size: 1024).write(to: outputDirectory.appending(path: "AppIcon.png"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = [
    "--convert", "icns",
    "--output", outputDirectory.appending(path: "AppIcon.icns").path,
    iconset.path,
]
try? iconutil.run()
iconutil.waitUntilExit()
if iconutil.terminationStatus != 0 {
    // Fallback direct Apple ICNS container assembly when sandboxed from iconservicesd
    let icnsEntries: [(String, String)] = [
        ("icp4", "icon_16x16.png"),
        ("ic11", "icon_16x16@2x.png"),
        ("icp5", "icon_32x32.png"),
        ("ic12", "icon_32x32@2x.png"),
        ("ic07", "icon_128x128.png"),
        ("ic13", "icon_128x128@2x.png"),
        ("ic08", "icon_256x256.png"),
        ("ic14", "icon_256x256@2x.png"),
        ("ic09", "icon_512x512.png"),
        ("ic10", "icon_512x512@2x.png"),
    ]
    var chunks = Data()
    for (osType, filename) in icnsEntries {
        let payload = try Data(contentsOf: iconset.appending(path: filename))
        var lengthBE = UInt32(8 + payload.count).bigEndian
        chunks.append(contentsOf: osType.utf8)
        withUnsafeBytes(of: &lengthBE) { chunks.append(contentsOf: $0) }
        chunks.append(payload)
    }
    var icnsData = Data("icns".utf8)
    var totalLengthBE = UInt32(8 + chunks.count).bigEndian
    withUnsafeBytes(of: &totalLengthBE) { icnsData.append(contentsOf: $0) }
    icnsData.append(chunks)
    try icnsData.write(to: outputDirectory.appending(path: "AppIcon.icns"), options: .atomic)
}
try? fileManager.removeItem(at: iconset)
