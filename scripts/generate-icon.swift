#!/usr/bin/env swift
// Generates a macOS AppIcon.appiconset from Assets/AppIconSource.png.

import AppKit
import Foundation

let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
let sourceURL = root.appendingPathComponent("Assets/AppIconSource.png")
let assetsURL = root.appendingPathComponent("Sources/SwiftFreeApp/Resources/Assets.xcassets")
let appIconSetURL = assetsURL.appendingPathComponent("AppIcon.appiconset")

guard let sourceImage = NSImage(contentsOf: sourceURL),
      let sourceCGImage = sourceImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("Unable to load \(sourceURL.path)")
}

let canvasSize = 1024
let inset = 100
let contentSize = canvasSize - inset * 2
let contentRect = CGRect(x: inset, y: inset, width: contentSize, height: contentSize)
let cornerRadius = CGFloat(contentSize) * 0.225

func makeContext(width: Int, height: Int) -> CGContext {
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Unable to create bitmap context")
    }
    return context
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let destination = CGImageDestinationCreateWithURL(
        url as CFURL,
        "public.png" as CFString,
        1,
        nil
    ) else {
        fatalError("Unable to create image destination for \(url.path)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        fatalError("Unable to write \(url.path)")
    }
}

func resized(_ image: CGImage, to size: Int) -> CGImage {
    let context = makeContext(width: size, height: size)
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    guard let result = context.makeImage() else {
        fatalError("Unable to resize icon to \(size)x\(size)")
    }
    return result
}

// Build the 1024x1024 master on the standard macOS icon grid:
// 100 px transparent margin + 824 px rounded-square content area.
let masterContext = makeContext(width: canvasSize, height: canvasSize)
masterContext.clear(CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize))
masterContext.interpolationQuality = .high
masterContext.addPath(
    CGPath(
        roundedRect: contentRect,
        cornerWidth: cornerRadius,
        cornerHeight: cornerRadius,
        transform: nil
    )
)
masterContext.clip()
masterContext.draw(sourceCGImage, in: contentRect)

guard let masterImage = masterContext.makeImage() else {
    fatalError("Unable to create master icon")
}

let outputs: [(size: Int, filename: String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]

try? FileManager.default.removeItem(at: appIconSetURL)
try FileManager.default.createDirectory(at: appIconSetURL, withIntermediateDirectories: true)

for output in outputs {
    let image = output.size == canvasSize
        ? masterImage
        : resized(masterImage, to: output.size)
    let url = appIconSetURL.appendingPathComponent(output.filename)
    writePNG(image, to: url)
    print("Generated \(output.filename) (\(output.size)x\(output.size))")
}

let contents = """
{
  "images" : [
    {
      "filename" : "icon_16x16.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "16x16"
    },
    {
      "filename" : "icon_16x16@2x.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "16x16"
    },
    {
      "filename" : "icon_32x32.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "32x32"
    },
    {
      "filename" : "icon_32x32@2x.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "32x32"
    },
    {
      "filename" : "icon_128x128.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "128x128"
    },
    {
      "filename" : "icon_128x128@2x.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "128x128"
    },
    {
      "filename" : "icon_256x256.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "256x256"
    },
    {
      "filename" : "icon_256x256@2x.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "256x256"
    },
    {
      "filename" : "icon_512x512.png",
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "512x512"
    },
    {
      "filename" : "icon_512x512@2x.png",
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "512x512"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

"""

try contents.write(
    to: appIconSetURL.appendingPathComponent("Contents.json"),
    atomically: true,
    encoding: .utf8
)

let catalogContents = """
{
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

"""

try catalogContents.write(
    to: assetsURL.appendingPathComponent("Contents.json"),
    atomically: true,
    encoding: .utf8
)

print("Created \(appIconSetURL.path)")
