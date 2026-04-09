#!/usr/bin/env swift
// Generates AppIcon.icns from SF Symbol "memorychip.fill"

import AppKit

let sizes: [(CGFloat, String)] = [
    (16, "icon_16x16"),
    (32, "icon_16x16@2x"),
    (32, "icon_32x32"),
    (64, "icon_32x32@2x"),
    (128, "icon_128x128"),
    (256, "icon_128x128@2x"),
    (256, "icon_256x256"),
    (512, "icon_256x256@2x"),
    (512, "icon_512x512"),
    (1024, "icon_512x512@2x"),
]

func renderIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    let ctx = NSGraphicsContext.current!.cgContext

    // Background: rounded rect with gradient
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let cornerRadius = size * 0.22
    let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Gradient: deep blue to teal
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 0.1, green: 0.15, blue: 0.4, alpha: 1.0),
        CGColor(red: 0.0, green: 0.55, blue: 0.65, alpha: 1.0),
] as CFArray
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0])!

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
    ctx.restoreGState()

    // SF Symbol
    let symbolSize = size * 0.55
    let config = NSImage.SymbolConfiguration(pointSize: symbolSize, weight: .medium)
    if let symbol = NSImage(systemSymbolName: "memorychip.fill", accessibilityDescription: nil)?.withSymbolConfiguration(config) {
        let symbolRect = symbol.size
        let x = (size - symbolRect.width) / 2
        let y = (size - symbolRect.height) / 2

        // Draw white symbol
        let tinted = NSImage(size: symbolRect)
        tinted.lockFocus()
        NSColor.white.set()
        NSRect(origin: .zero, size: symbolRect).fill(using: .sourceOver)
        symbol.draw(in: NSRect(origin: .zero, size: symbolRect), from: .zero, operation: .destinationIn, fraction: 1.0)
        tinted.unlockFocus()

        tinted.draw(in: NSRect(x: x, y: y, width: symbolRect.width, height: symbolRect.height),
                    from: .zero, operation: .sourceOver, fraction: 0.95)
}

    image.unlockFocus()
    return image
}

// Create .iconset directory
let scriptDir = URL(fileURLWithPath: #file).deletingLastPathComponent()
let appDir = scriptDir.deletingLastPathComponent()
let iconsetDir = appDir.appendingPathComponent("AppIcon.iconset")
let icnsPath = appDir.appendingPathComponent("AppIcon.icns")

try? FileManager.default.removeItem(at: iconsetDir)
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

for (size, name) in sizes {
    let img = renderIcon(size: size)
    guard let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        print("Failed to render \(name)")
        continue
    }
    let filePath = iconsetDir.appendingPathComponent("\(name).png")
    try png.write(to: filePath)
    print("Generated \(name).png (\(Int(size))x\(Int(size)))")
}

// Convert to .icns
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", icnsPath.path]
try process.run()
process.waitUntilExit()

if process.terminationStatus == 0 {
    print("Created AppIcon.icns at \(icnsPath.path)")
    try? FileManager.default.removeItem(at: iconsetDir)
} else {
    print("iconutil failed with status \(process.terminationStatus)")
}
