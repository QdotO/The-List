#!/usr/bin/env swift

import Cocoa
import Foundation

// MARK: - Colors (matching your app theme)
struct IconColors {
    static let background = NSColor(red: 0.98, green: 0.97, blue: 0.95, alpha: 1.0)  // Warm off-white
    static let ink = NSColor(red: 0.08, green: 0.08, blue: 0.1, alpha: 1.0)  // Deep charcoal
    static let purple = NSColor(red: 0.38, green: 0.22, blue: 0.85, alpha: 1.0)
    static let teal = NSColor(red: 0.15, green: 0.55, blue: 0.55, alpha: 1.0)
    static let amber = NSColor(red: 0.85, green: 0.55, blue: 0.15, alpha: 1.0)
    static let green = NSColor(red: 0.18, green: 0.72, blue: 0.45, alpha: 1.0)
    static let inkTertiary = NSColor(red: 0.65, green: 0.65, blue: 0.67, alpha: 1.0)
}

let size: CGFloat = 1024
let outputDir = FileManager.default.currentDirectoryPath + "/GeneratedIcons"

// Create output directory
try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

func saveImage(_ image: NSImage, name: String) {
    guard let tiffData = image.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiffData),
        let pngData = bitmap.representation(using: .png, properties: [:])
    else {
        print("Failed to create \(name)")
        return
    }

    let path = outputDir + "/\(name).png"
    do {
        try pngData.write(to: URL(fileURLWithPath: path))
        print("✓ Created: \(name).png")
    } catch {
        print("✗ Failed to save \(name): \(error)")
    }
}

// MARK: - Option 1: Stacked Bars
func generateStackedBars() -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    // Background
    IconColors.background.setFill()
    NSRect(x: 0, y: 0, width: size, height: size).fill()

    // Bar dimensions
    let barHeight: CGFloat = 80
    let spacing: CGFloat = 60
    let leftMargin: CGFloat = 200
    let centerY: CGFloat = size / 2

    // Bar 1 - Purple (longest)
    IconColors.purple.setFill()
    NSRect(x: leftMargin, y: centerY + spacing + barHeight / 2, width: 580, height: barHeight)
        .fill()

    // Bar 2 - Ink/Black (medium)
    IconColors.ink.setFill()
    NSRect(x: leftMargin, y: centerY - barHeight / 2, width: 480, height: barHeight).fill()

    // Bar 3 - Teal (shorter)
    IconColors.teal.setFill()
    NSRect(x: leftMargin, y: centerY - spacing - barHeight * 1.5, width: 380, height: barHeight)
        .fill()

    image.unlockFocus()
    return image
}

// MARK: - Option 2: Checkbox Stack
func generateCheckboxStack() -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    // Background
    IconColors.background.setFill()
    NSRect(x: 0, y: 0, width: size, height: size).fill()

    let boxSize: CGFloat = 90
    let lineHeight: CGFloat = 60
    let lineLength: CGFloat = 400
    let spacing: CGFloat = 140
    let leftMargin: CGFloat = 200
    let centerY: CGFloat = size / 2
    let strokeWidth: CGFloat = 8

    // Row 1 - Empty checkbox + line
    IconColors.ink.setStroke()
    let box1 = NSBezierPath(
        rect: NSRect(x: leftMargin, y: centerY + spacing, width: boxSize, height: boxSize))
    box1.lineWidth = strokeWidth
    box1.stroke()
    IconColors.ink.setFill()
    NSRect(
        x: leftMargin + boxSize + 40, y: centerY + spacing + boxSize / 2 - lineHeight / 2,
        width: lineLength, height: lineHeight
    ).fill()

    // Row 2 - Filled checkbox + line (with purple accent)
    IconColors.purple.setFill()
    NSRect(x: leftMargin, y: centerY - boxSize / 2, width: boxSize, height: boxSize).fill()
    // Inner filled square
    IconColors.background.setFill()
    let innerInset: CGFloat = 25
    NSRect(
        x: leftMargin + innerInset, y: centerY - boxSize / 2 + innerInset,
        width: boxSize - innerInset * 2, height: boxSize - innerInset * 2
    ).fill()
    IconColors.purple.setFill()
    let checkInset: CGFloat = 32
    NSRect(
        x: leftMargin + checkInset, y: centerY - boxSize / 2 + checkInset,
        width: boxSize - checkInset * 2, height: boxSize - checkInset * 2
    ).fill()

    IconColors.ink.setFill()
    NSRect(
        x: leftMargin + boxSize + 40, y: centerY - lineHeight / 2, width: lineLength - 80,
        height: lineHeight
    ).fill()

    // Row 3 - Empty checkbox + line
    IconColors.ink.setStroke()
    let box3 = NSBezierPath(
        rect: NSRect(x: leftMargin, y: centerY - spacing - boxSize, width: boxSize, height: boxSize)
    )
    box3.lineWidth = strokeWidth
    box3.stroke()
    IconColors.ink.setFill()
    NSRect(
        x: leftMargin + boxSize + 40, y: centerY - spacing - boxSize / 2 - lineHeight / 2,
        width: lineLength + 50, height: lineHeight
    ).fill()

    image.unlockFocus()
    return image
}

// MARK: - Option 3: Color Bar Edge (Minimal)
func generateColorBarEdge() -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    // Background
    IconColors.background.setFill()
    NSRect(x: 0, y: 0, width: size, height: size).fill()

    let barWidth: CGFloat = 50
    let barHeight: CGFloat = 160
    let spacing: CGFloat = 80
    let leftMargin: CGFloat = 380
    let centerY: CGFloat = size / 2

    // Bar 1 - Purple
    IconColors.purple.setFill()
    NSRect(x: leftMargin, y: centerY + spacing + barHeight / 2, width: barWidth, height: barHeight)
        .fill()

    // Bar 2 - Ink
    IconColors.ink.setFill()
    NSRect(x: leftMargin, y: centerY - barHeight / 2, width: barWidth, height: barHeight).fill()

    // Bar 3 - Teal
    IconColors.teal.setFill()
    NSRect(
        x: leftMargin, y: centerY - spacing - barHeight * 1.5, width: barWidth, height: barHeight
    ).fill()

    // Subtle lines extending from bars
    IconColors.inkTertiary.setFill()
    NSRect(x: leftMargin + barWidth + 30, y: centerY + spacing + barHeight, width: 200, height: 8)
        .fill()
    NSRect(x: leftMargin + barWidth + 30, y: centerY, width: 280, height: 8).fill()
    NSRect(x: leftMargin + barWidth + 30, y: centerY - spacing - barHeight, width: 150, height: 8)
        .fill()

    image.unlockFocus()
    return image
}

// MARK: - Option 4: Typography
func generateTypography() -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    // Background
    IconColors.background.setFill()
    NSRect(x: 0, y: 0, width: size, height: size).fill()

    let centerX: CGFloat = size / 2
    let centerY: CGFloat = size / 2

    // "THE" - small, light
    let theFont = NSFont.systemFont(ofSize: 80, weight: .medium)
    let theAttrs: [NSAttributedString.Key: Any] = [
        .font: theFont,
        .foregroundColor: IconColors.inkTertiary,
        .kern: 12,
    ]
    let theString = NSAttributedString(string: "THE", attributes: theAttrs)
    let theSize = theString.size()
    theString.draw(at: NSPoint(x: centerX - theSize.width / 2, y: centerY + 60))

    // "LIST" - bold, black
    let listFont = NSFont.systemFont(ofSize: 220, weight: .black)
    let listAttrs: [NSAttributedString.Key: Any] = [
        .font: listFont,
        .foregroundColor: IconColors.ink,
        .kern: -8,
    ]
    let listString = NSAttributedString(string: "LIST", attributes: listAttrs)
    let listSize = listString.size()
    listString.draw(at: NSPoint(x: centerX - listSize.width / 2, y: centerY - 200))

    image.unlockFocus()
    return image
}

// MARK: - Option 5: Dots + Lines
func generateDotsAndLines() -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    // Background
    IconColors.background.setFill()
    NSRect(x: 0, y: 0, width: size, height: size).fill()

    let dotSize: CGFloat = 70
    let lineHeight: CGFloat = 50
    let spacing: CGFloat = 130
    let leftMargin: CGFloat = 220
    let centerY: CGFloat = size / 2

    let colors = [IconColors.purple, IconColors.ink, IconColors.teal]
    let lineLengths: [CGFloat] = [420, 350, 480]

    for (index, color) in colors.enumerated() {
        let yOffset = CGFloat(1 - index) * spacing
        let y = centerY + yOffset

        // Dot
        color.setFill()
        let dotRect = NSRect(x: leftMargin, y: y - dotSize / 2, width: dotSize, height: dotSize)
        NSBezierPath(ovalIn: dotRect).fill()

        // Line
        IconColors.ink.setFill()
        NSRect(
            x: leftMargin + dotSize + 40, y: y - lineHeight / 2, width: lineLengths[index],
            height: lineHeight
        ).fill()
    }

    image.unlockFocus()
    return image
}

// MARK: - Generate All Icons
print("Generating app icons...")
print("Output directory: \(outputDir)\n")

saveImage(generateStackedBars(), name: "Icon_Option1_StackedBars")
saveImage(generateCheckboxStack(), name: "Icon_Option2_CheckboxStack")
saveImage(generateColorBarEdge(), name: "Icon_Option3_ColorBarEdge")
saveImage(generateTypography(), name: "Icon_Option4_Typography")
saveImage(generateDotsAndLines(), name: "Icon_Option5_DotsAndLines")

print("\n✅ All icons generated in: \(outputDir)")
