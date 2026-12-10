#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// Generates crisp 2x Retina Dark & Light GitHub README hero banners
// combining OpenNotch's brand emblem (public/logo-on.png) with Apple industrial minimalism.

let args = CommandLine.arguments
guard args.count >= 4 else {
    fputs("Uso: generate-readme-hero.swift <logo-png> <out-dark-png> <out-light-png>\n", stderr)
    exit(1)
}

let logoURL = URL(fileURLWithPath: args[1])
let outDarkURL = URL(fileURLWithPath: args[2])
let outLightURL = URL(fileURLWithPath: args[3])

guard let imgSrc = CGImageSourceCreateWithURL(logoURL as CFURL, nil),
      let logoImage = CGImageSourceCreateImageAtIndex(imgSrc, 0, nil)
else {
    fputs("Error: no se pudo abrir \(logoURL.path)\n", stderr)
    exit(1)
}

enum BannerTheme {
    case dark
    case light
}

func makeNotchTopPath(centerX: CGFloat, topY: CGFloat, bodyWidth: CGFloat, height: CGFloat, topR: CGFloat, botR: CGFloat) -> CGPath {
    // CoreGraphics y-axis is bottom-up, so topY is the upper horizontal edge and notch drops downward to (topY - height)
    let leftWall = centerX - bodyWidth / 2.0
    let rightWall = centerX + bodyWidth / 2.0
    let bottomY = topY - height
    let k: CGFloat = 0.62

    let path = CGMutablePath()
    path.move(to: CGPoint(x: leftWall - topR, y: topY))
    path.addQuadCurve(
        to: CGPoint(x: leftWall, y: topY - topR),
        control: CGPoint(x: leftWall, y: topY)
    )
    path.addLine(to: CGPoint(x: leftWall, y: bottomY + botR))
    path.addCurve(
        to: CGPoint(x: leftWall + botR, y: bottomY),
        control1: CGPoint(x: leftWall, y: bottomY + botR * (1 - k)),
        control2: CGPoint(x: leftWall + botR * (1 - k), y: bottomY)
    )
    path.addLine(to: CGPoint(x: rightWall - botR, y: bottomY))
    path.addCurve(
        to: CGPoint(x: rightWall, y: bottomY + botR),
        control1: CGPoint(x: rightWall - botR * (1 - k), y: bottomY),
        control2: CGPoint(x: rightWall, y: bottomY + botR * (1 - k))
    )
    path.addLine(to: CGPoint(x: rightWall, y: topY - topR))
    path.addQuadCurve(
        to: CGPoint(x: rightWall + topR, y: topY),
        control: CGPoint(x: rightWall, y: topY)
    )
    path.closeSubpath()
    return path
}

func renderBanner(theme: BannerTheme, logo: CGImage) -> CGImage? {
    let width = 1600
    let height = 440
    let w = CGFloat(width)
    let h = CGFloat(height)

    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(
              data: nil,
              width: width,
              height: height,
              bitsPerComponent: 8,
              bytesPerRow: 0,
              space: colorSpace,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          )
    else { return nil }

    ctx.interpolationQuality = .high
    ctx.setShouldAntialias(true)
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldSmoothFonts(true)

    let cardRect = CGRect(x: 16, y: 16, width: w - 32, height: h - 32)
    let cardRadius: CGFloat = 34
    let cardPath = RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
        .path(in: cardRect)
        .cgPath

    // 1. Card Background Fill
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    let bgColors: [CGColor] = switch theme {
    case .dark:
        [
            CGColor(red: 0.045, green: 0.047, blue: 0.055, alpha: 1.0),
            CGColor(red: 0.025, green: 0.026, blue: 0.032, alpha: 1.0),
        ]
    case .light:
        [
            CGColor(red: 0.985, green: 0.986, blue: 0.990, alpha: 1.0),
            CGColor(red: 0.958, green: 0.960, blue: 0.968, alpha: 1.0),
        ]
    }
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: w / 2, y: cardRect.maxY),
            end: CGPoint(x: w / 2, y: cardRect.minY),
            options: []
        )
    }

    // 2. Subtle architectural micro-dot grid (pure technical minimalism)
    let dotColor = theme == .dark
        ? CGColor(red: 1, green: 1, blue: 1, alpha: 0.045)
        : CGColor(red: 0, green: 0, blue: 0, alpha: 0.055)
    ctx.setFillColor(dotColor)
    let gridStep: CGFloat = 28
    var gx = cardRect.minX + 24
    while gx < cardRect.maxX - 16 {
        var gy = cardRect.minY + 24
        while gy < cardRect.maxY - 16 {
            ctx.fillEllipse(in: CGRect(x: gx - 1, y: gy - 1, width: 2, height: 2))
            gy += gridStep
        }
        gx += gridStep
    }

    // 3. Soft warm vermilion ambient aura behind the logo mark (centered lockup)
    let logoCenter = CGPoint(x: 334, y: 196)
    let auraAlpha: CGFloat = theme == .dark ? 0.22 : 0.14
    let auraColors: [CGColor] = [
        CGColor(red: 0.84, green: 0.31, blue: 0.04, alpha: auraAlpha),
        CGColor(red: 0.84, green: 0.31, blue: 0.04, alpha: 0.0),
    ]
    if let aura = CGGradient(colorsSpace: colorSpace, colors: auraColors as CFArray, locations: [0, 1]) {
        ctx.drawRadialGradient(
            aura,
            startCenter: logoCenter,
            startRadius: 10,
            endCenter: logoCenter,
            endRadius: 270,
            options: []
        )
    }

    // 4. Signature Hardware Notch Silhouette dipping cleanly from the top edge
    let notchBodyWidth: CGFloat = 340
    let notchHeight: CGFloat = 46
    let notchPath = makeNotchTopPath(
        centerX: w / 2.0,
        topY: cardRect.maxY,
        bodyWidth: notchBodyWidth,
        height: notchHeight,
        topR: 12,
        botR: 16
    )
    ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    ctx.addPath(notchPath)
    ctx.fillPath()
    if theme == .dark {
        ctx.addPath(notchPath)
        ctx.setLineWidth(1.0)
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.12))
        ctx.strokePath()
    }

    // Subtle Dynamic Island micro-elements inside the top notch silhouette (left micro-cover, right 5-bar waveform)
    let notchMidY = cardRect.maxY - notchHeight / 2.0
    let miniArtRect = CGRect(x: w / 2.0 - notchBodyWidth / 2.0 + 18, y: notchMidY - 11, width: 22, height: 22)
    let miniArtPath = RoundedRectangle(cornerRadius: 6, style: .continuous).path(in: miniArtRect).cgPath
    ctx.saveGState()
    ctx.addPath(miniArtPath)
    ctx.clip()
    ctx.draw(logo, in: miniArtRect)
    ctx.restoreGState()

    // Subtle camera lens dot in center
    ctx.setFillColor(CGColor(red: 0.10, green: 0.11, blue: 0.14, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: w / 2.0 - 5.5, y: notchMidY - 5.5, width: 11, height: 11))
    ctx.setFillColor(CGColor(red: 0.22, green: 0.28, blue: 0.42, alpha: 0.55))
    ctx.fillEllipse(in: CGRect(x: w / 2.0 - 2.2, y: notchMidY - 2.2, width: 4.4, height: 4.4))

    // 5-bar orange-tinted audio spectrum on the right ear of the top notch
    let barHeights: [CGFloat] = [8, 16, 12, 18, 9]
    let barStartX = w / 2.0 + notchBodyWidth / 2.0 - 44
    ctx.setFillColor(CGColor(red: 0.94, green: 0.44, blue: 0.16, alpha: 0.95))
    for (i, bh) in barHeights.enumerated() {
        let bx = barStartX + CGFloat(i) * 5.2
        let br = CGRect(x: bx, y: notchMidY - bh / 2.0, width: 2.6, height: bh)
        let bp = CGPath(roundedRect: br, cornerWidth: 1.3, cornerHeight: 1.3, transform: nil)
        ctx.addPath(bp)
        ctx.fillPath()
    }

    // 5. Logo Squircle Emblem (left-center)
    let logoSize: CGFloat = 160
    let logoRect = CGRect(
        x: logoCenter.x - logoSize / 2.0,
        y: logoCenter.y - logoSize / 2.0,
        width: logoSize,
        height: logoSize
    )
    let logoCorner = logoSize * 0.225
    let logoSquircle = RoundedRectangle(cornerRadius: logoCorner, style: .continuous)
        .path(in: logoRect)
        .cgPath

    // Elevation shadow for the squircle emblem
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -10),
        blur: 26,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: theme == .dark ? 0.55 : 0.22)
    )
    ctx.addPath(logoSquircle)
    ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(logoSquircle)
    ctx.clip()
    ctx.draw(logo, in: logoRect)
    ctx.addPath(
        RoundedRectangle(cornerRadius: logoCorner - 0.75, style: .continuous)
            .path(in: logoRect.insetBy(dx: 0.75, dy: 0.75))
            .cgPath
    )
    ctx.setLineWidth(1.5)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.20))
    ctx.strokePath()
    ctx.restoreGState()

    // 6. Native SF Pro Display & SF Mono Typography via NSGraphicsContext
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx

    let textX: CGFloat = 458

    let primaryTextColor = theme == .dark
        ? NSColor(white: 0.97, alpha: 1.0)
        : NSColor(white: 0.08, alpha: 1.0)
    let secondaryTextColor = theme == .dark
        ? NSColor(white: 0.62, alpha: 1.0)
        : NSColor(white: 0.36, alpha: 1.0)
    let accentTextColor = NSColor(red: 0.90, green: 0.37, blue: 0.10, alpha: 1.0)

    // Main Wordmark: "OpenNotch"
    let titleFont = NSFont.systemFont(ofSize: 78, weight: .bold)
    let titleAttr: [NSAttributedString.Key: Any] = [
        .font: titleFont,
        .foregroundColor: primaryTextColor,
        .kern: -2.2,
    ]
    NSAttributedString(string: "OpenNotch", attributes: titleAttr)
        .draw(at: CGPoint(x: textX, y: 204))

    // Version badge pill next to wordmark
    let pillRect = CGRect(x: textX + 412, y: 234, width: 106, height: 30)
    let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: 15, yRadius: 15)
    (theme == .dark ? NSColor(white: 1.0, alpha: 0.07) : NSColor(white: 0.0, alpha: 0.055)).setFill()
    pillPath.fill()
    (theme == .dark ? NSColor(white: 1.0, alpha: 0.13) : NSColor(white: 0.0, alpha: 0.10)).setStroke()
    pillPath.lineWidth = 1
    pillPath.stroke()

    let pillAttr: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 13.5, weight: .semibold),
        .foregroundColor: accentTextColor,
        .kern: 0.6,
    ]
    let pillStr = NSAttributedString(string: "macOS 15+", attributes: pillAttr)
    let pillStrSize = pillStr.size()
    pillStr.draw(at: CGPoint(
        x: pillRect.midX - pillStrSize.width / 2.0,
        y: pillRect.midY - pillStrSize.height / 2.0 - 0.5
    ))

    // Subtitle
    let subAttr: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 23.5, weight: .regular),
        .foregroundColor: secondaryTextColor,
        .kern: -0.2,
    ]
    NSAttributedString(
        string: "Hardware-merged Dynamic Island for MacBook · Spotify · Apple Silicon",
        attributes: subAttr
    ).draw(at: CGPoint(x: textX + 2, y: 162))

    // Technical Monospace Spec Bar
    let specLine = NSMutableAttributedString()
    let specMono = NSFont.monospacedSystemFont(ofSize: 14.5, weight: .medium)
    let specMuted = theme == .dark ? NSColor(white: 0.48, alpha: 1.0) : NSColor(white: 0.44, alpha: 1.0)
    let specBright = theme == .dark ? NSColor(white: 0.80, alpha: 1.0) : NSColor(white: 0.18, alpha: 1.0)
    let sepColor = theme == .dark ? NSColor(white: 1.0, alpha: 0.20) : NSColor(white: 0.0, alpha: 0.22)

    let specs: [(String, String)] = [
        ("SWIFT 6", "NATIVE"),
        ("179×32 PT", "EXACT NOTCH"),
        ("19 MB", "FOOTPRINT"),
        ("0.0%", "IDLE CPU"),
    ]
    for (idx, pair) in specs.enumerated() {
        if idx > 0 {
            specLine.append(NSAttributedString(string: "   │   ", attributes: [.font: specMono, .foregroundColor: sepColor]))
        }
        specLine.append(NSAttributedString(string: pair.0 + " ", attributes: [.font: specMono, .foregroundColor: specBright]))
        specLine.append(NSAttributedString(string: pair.1, attributes: [.font: specMono, .foregroundColor: specMuted]))
    }
    specLine.draw(at: CGPoint(x: textX + 2, y: 112))

    NSGraphicsContext.restoreGraphicsState()
    ctx.restoreGState()

    // 7. Outer Hairline Card Border
    ctx.addPath(cardPath)
    ctx.setLineWidth(1.5)
    ctx.setStrokeColor(
        theme == .dark
            ? CGColor(red: 1, green: 1, blue: 1, alpha: 0.11)
            : CGColor(red: 0, green: 0, blue: 0, alpha: 0.09)
    )
    ctx.strokePath()

    return ctx.makeImage()
}

func savePNG(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "HeroGen", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "HeroGen", code: 2)
    }
}

guard let darkImg = renderBanner(theme: .dark, logo: logoImage),
      let lightImg = renderBanner(theme: .light, logo: logoImage)
else {
    fputs("Error al renderizar banners\n", stderr)
    exit(1)
}

try savePNG(darkImg, to: outDarkURL)
try savePNG(lightImg, to: outLightURL)
print("[OpenNotch] Banners generados: \(outDarkURL.lastPathComponent), \(outLightURL.lastPathComponent)")
