#!/usr/bin/env swift

import Cocoa
import Foundation

struct IconColors {
    static let background = NSColor(red: 0.98, green: 0.97, blue: 0.95, alpha: 1.0)
    static let ink = NSColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1.0)
    static let purple = NSColor(red: 0.38, green: 0.22, blue: 0.85, alpha: 1.0)
    static let amber = NSColor(red: 0.85, green: 0.55, blue: 0.15, alpha: 1.0)
    static let red = NSColor(red: 0.92, green: 0.28, blue: 0.28, alpha: 1.0)
    static let teal = NSColor(red: 0.15, green: 0.55, blue: 0.55, alpha: 1.0)
    static let green = NSColor(red: 0.18, green: 0.72, blue: 0.45, alpha: 1.0)
}

let size: CGFloat = 1024
let repoRoot = FileManager.default.currentDirectoryPath
let outputDir = repoRoot + "/GeneratedIcons"
let appIconPath = repoRoot + "/The List/Assets.xcassets/AppIcon.appiconset/AppIcon.png"

try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

func roundedPath(_ rect: NSRect, radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func drawCard(rect: NSRect, color: NSColor, radius: CGFloat, lineWidth: CGFloat = 6) {
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.18)
    shadow.shadowBlurRadius = 18
    shadow.shadowOffset = NSSize(width: 0, height: -10)

    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    color.setFill()
    roundedPath(rect, radius: radius).fill()
    NSGraphicsContext.restoreGraphicsState()

    color.setFill()
    roundedPath(rect, radius: radius).fill()

    NSColor.black.withAlphaComponent(0.16).setStroke()
    let strokePath = roundedPath(rect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2), radius: radius - lineWidth / 2)
    strokePath.lineWidth = lineWidth
    strokePath.stroke()
}

func drawGrabLine(in rect: NSRect, color: NSColor, yOffset: CGFloat) {
    let lineRect = NSRect(
        x: rect.minX + 64,
        y: rect.maxY - yOffset,
        width: 250,
        height: 22
    )
    color.withAlphaComponent(0.28).setFill()
    roundedPath(lineRect, radius: 11).fill()
}

func generateWalletStackIcon() -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    NSGraphicsContext.current?.imageInterpolation = .high
    IconColors.background.setFill()
    NSRect(x: 0, y: 0, width: size, height: size).fill()

    let cardWidth: CGFloat = 716
    let cardHeight: CGFloat = 186
    let left: CGFloat = 154
    let bottom: CGFloat = 140
    let reveal: CGFloat = 104
    let radius: CGFloat = 46
    let colors = [
        IconColors.green,
        IconColors.teal,
        IconColors.red,
        IconColors.amber,
        IconColors.ink,
        IconColors.purple,
    ]

    for (index, color) in colors.enumerated() {
        let rect = NSRect(
            x: left,
            y: bottom + CGFloat(index) * reveal,
            width: cardWidth,
            height: cardHeight
        )
        drawCard(rect: rect, color: color, radius: radius)

        if index >= 3 {
            let foreground = (color == IconColors.ink || color == IconColors.purple)
                ? NSColor.white
                : IconColors.ink
            drawGrabLine(in: rect, color: foreground, yOffset: 60)
        }
    }

    let badgeRect = NSRect(x: 610, y: 718, width: 150, height: 150)
    IconColors.background.setFill()
    roundedPath(badgeRect, radius: 75).fill()

    IconColors.ink.setStroke()
    let checkPath = NSBezierPath()
    checkPath.move(to: NSPoint(x: 654, y: 792))
    checkPath.line(to: NSPoint(x: 688, y: 755))
    checkPath.line(to: NSPoint(x: 735, y: 828))
    checkPath.lineWidth = 20
    checkPath.lineCapStyle = .round
    checkPath.lineJoinStyle = .round
    checkPath.stroke()

    image.unlockFocus()
    return image
}

func saveImage(_ image: NSImage, path: String) throws {
    guard
        let tiffData = image.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiffData),
        let pngData = bitmap.representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "IconGenerator", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not render PNG"])
    }

    try pngData.write(to: URL(fileURLWithPath: path), options: .atomic)
}

let icon = generateWalletStackIcon()
let previewPath = outputDir + "/Icon_WalletStack_AppIcon.png"
try saveImage(icon, path: previewPath)
try saveImage(icon, path: appIconPath)

print("Generated: \(previewPath)")
print("Updated: \(appIconPath)")
