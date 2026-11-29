import AppKit

func renderIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let margin = size * 0.08
    let contentRect = rect.insetBy(dx: margin, dy: margin)
    let cornerRadius = contentRect.width * 0.22

    // Drop shadow under squircle
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.03),
                  blur: size * 0.08,
                  color: NSColor.black.withAlphaComponent(0.45).cgColor)

    // Base squircle
    let path = CGPath(roundedRect: contentRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    ctx.addPath(path)
    ctx.setFillColor(NSColor(red: 0.12, green: 0.13, blue: 0.16, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Inner gradient on squircle
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        NSColor(red: 0.20, green: 0.22, blue: 0.28, alpha: 1.0).cgColor,
        NSColor(red: 0.10, green: 0.11, blue: 0.14, alpha: 1.0).cgColor
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(gradient,
                               start: CGPoint(x: contentRect.midX, y: contentRect.maxY),
                               end: CGPoint(x: contentRect.midX, y: contentRect.minY),
                               options: [])
    }

    // Subtle top inner highlight
    let highlightPath = CGPath(roundedRect: contentRect.insetBy(dx: 1, dy: 1), cornerWidth: cornerRadius - 1, cornerHeight: cornerRadius - 1, transform: nil)
    ctx.addPath(highlightPath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokePath()

    ctx.restoreGState()

    // Vibrant Apple Blue #007AFF for the vector symbol
    let vectorBlue = NSColor(srgbRed: 0.0 / 255.0, green: 122.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0)

    // Bold SF Symbol "text.viewfinder" centered
    let symbolPointSize = contentRect.width * 0.48
    let pointCfg = NSImage.SymbolConfiguration(pointSize: symbolPointSize, weight: .bold)
    let colorCfg = NSImage.SymbolConfiguration(paletteColors: [vectorBlue])
    let cfg = pointCfg.applying(colorCfg)

    if let symbol = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: nil)?
        .withSymbolConfiguration(cfg) {

        let symbolSize = symbol.size
        let symbolRect = CGRect(
            x: contentRect.midX - symbolSize.width / 2,
            y: contentRect.midY - symbolSize.height / 2,
            width: symbolSize.width,
            height: symbolSize.height
        )

        // Tinted symbol with crisp #007AFF vector color and subtle glow
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.015),
                      blur: size * 0.06,
                      color: vectorBlue.withAlphaComponent(0.4).cgColor)

        let tintedSymbol = NSImage(size: symbolSize)
        tintedSymbol.lockFocus()
        vectorBlue.set()
        NSRect(origin: .zero, size: symbolSize).fill()
        symbol.draw(in: NSRect(origin: .zero, size: symbolSize),
                    from: .zero,
                    operation: .destinationIn,
                    fraction: 1.0)
        tintedSymbol.unlockFocus()

        tintedSymbol.draw(in: symbolRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        ctx.restoreGState()
    }

    image.unlockFocus()
    return image
}

func savePNG(image: NSImage, at path: String, pixelSize: Int) {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return }

    rep.size = NSSize(width: pixelSize, height: pixelSize)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    image.draw(in: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize),
               from: .zero,
               operation: .copy,
               fraction: 1.0)

    NSGraphicsContext.restoreGraphicsState()

    if let pngData = rep.representation(using: .png, properties: [:]) {
        try? pngData.write(to: URL(fileURLWithPath: path))
    }
}

// Generate iconset
let fm = FileManager.default
let iconsetDir = "/tmp/Textract_AppIcon.iconset"
try? fm.removeItem(atPath: iconsetDir)
try? fm.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let sizes: [(Int, Int, String)] = [
    (16, 1, "icon_16x16.png"),
    (16, 2, "icon_16x16@2x.png"),
    (32, 1, "icon_32x32.png"),
    (32, 2, "icon_32x32@2x.png"),
    (128, 1, "icon_128x128.png"),
    (128, 2, "icon_128x128@2x.png"),
    (256, 1, "icon_256x256.png"),
    (256, 2, "icon_256x256@2x.png"),
    (512, 1, "icon_512x512.png"),
    (512, 2, "icon_512x512@2x.png")
]

for (pt, scale, name) in sizes {
    let px = pt * scale
    let img = renderIcon(size: CGFloat(px))
    savePNG(image: img, at: "\(iconsetDir)/\(name)", pixelSize: px)
}

print("Iconset generated successfully at \(iconsetDir)")
