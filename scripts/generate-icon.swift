#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// Reproducible macOS Sequoia App Icon generator (Apple HIG 1024px grid):
// - 824x824 continuous squircle (cornerRadius 185.4pt) centered on 1024x1024 transparent canvas
// - Subtle native macOS elevation shadow + delicate inner top specular highlight
// - Generates all 10 .iconset densities + compiles Resources/AppIcon.icns via iconutil

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("Uso: generate-icon.swift <source-image> <output-icns> [preview-1024-png]\n", stderr)
    exit(1)
}

let sourceURL = URL(fileURLWithPath: args[1])
let outputICNSURL = URL(fileURLWithPath: args[2])
let previewPNGURL = args.count >= 4 ? URL(fileURLWithPath: args[3]) : nil

guard let imageSource = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
      let sourceImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil)
else {
    fputs("Error: no se pudo cargar la imagen fuente en \(sourceURL.path)\n", stderr)
    exit(1)
}

func renderMasterIcon(from source: CGImage, canvasSize: Int = 1024) -> CGImage? {
    let size = CGFloat(canvasSize)
    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(
              data: nil,
              width: canvasSize,
              height: canvasSize,
              bitsPerComponent: 8,
              bytesPerRow: 0,
              space: colorSpace,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          )
    else { return nil }

    ctx.interpolationQuality = .high
    ctx.setShouldAntialias(true)
    ctx.setAllowsAntialiasing(true)

    // Apple macOS Big Sur / Sonoma / Sequoia official app icon proportions
    let inset = size * (100.0 / 1024.0)
    let bodySize = size - inset * 2.0
    let bodyRect = CGRect(x: inset, y: inset, width: bodySize, height: bodySize)
    let cornerRadius = bodySize * 0.225

    // Exact Apple continuous superellipse squircle path
    let squirclePath = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        .path(in: bodyRect)
        .cgPath

    // 1. Subtle macOS icon drop shadow (y is bottom-up in CoreGraphics)
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.012),
        blur: size * 0.024,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.30)
    )
    ctx.addPath(squirclePath)
    ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // 2. Clipped full-bleed source artwork inside the continuous squircle
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    let srcW = CGFloat(source.width)
    let srcH = CGFloat(source.height)
    let scale = max(bodyRect.width / srcW, bodyRect.height / srcH)
    let drawW = srcW * scale
    let drawH = srcH * scale
    let drawRect = CGRect(
        x: bodyRect.midX - drawW / 2.0,
        y: bodyRect.midY - drawH / 2.0,
        width: drawW,
        height: drawH
    )
    ctx.draw(source, in: drawRect)

    // 3. Delicate inner rim specular sheen for Apple-native depth on light & dark backdrops
    let innerRect = bodyRect.insetBy(dx: 0.75, dy: 0.75)
    let innerPath = RoundedRectangle(cornerRadius: cornerRadius - 0.75, style: .continuous)
        .path(in: innerRect)
        .cgPath
    ctx.addPath(innerPath)
    ctx.setLineWidth(1.5)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()
}

func resizeImage(_ image: CGImage, to pixels: Int) -> CGImage? {
    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(
              data: nil,
              width: pixels,
              height: pixels,
              bitsPerComponent: 8,
              bytesPerRow: 0,
              space: colorSpace,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          )
    else { return nil }

    ctx.interpolationQuality = .high
    ctx.setShouldAntialias(true)
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    return ctx.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "NotchIconGen", code: 1, userInfo: [NSLocalizedDescriptionKey: "Cannot create PNG destination"])
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "NotchIconGen", code: 2, userInfo: [NSLocalizedDescriptionKey: "Cannot finalize PNG"])
    }
}

guard let master1024 = renderMasterIcon(from: sourceImage, canvasSize: 1024) else {
    fputs("Error: falló el renderizado del ícono maestro 1024px\n", stderr)
    exit(1)
}

let fm = FileManager.default
try fm.createDirectory(at: outputICNSURL.deletingLastPathComponent(), withIntermediateDirectories: true)

if let previewPNGURL {
    try writePNG(master1024, to: previewPNGURL)
}

let tempDir = fm.temporaryDirectory.appendingPathComponent("NotchIcon-\(UUID().uuidString).iconset", isDirectory: true)
try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tempDir) }

let densities: [(name: String, pixels: Int)] = [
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

for item in densities {
    let rendered = item.pixels == 1024 ? master1024 : resizeImage(master1024, to: item.pixels)
    guard let rendered else {
        fputs("Error: falló el redimensionado a \(item.pixels)px\n", stderr)
        exit(1)
    }
    try writePNG(rendered, to: tempDir.appendingPathComponent(item.name))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", tempDir.path, "-o", outputICNSURL.path]
try iconutil.run()
iconutil.waitUntilExit()

guard iconutil.terminationStatus == 0 else {
    fputs("Error: iconutil devolvió código \(iconutil.terminationStatus)\n", stderr)
    exit(iconutil.terminationStatus)
}

print("[Notch] Ícono macOS generado correctamente: \(outputICNSURL.path)")
