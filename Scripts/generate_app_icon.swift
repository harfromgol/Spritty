#!/usr/bin/env swift
// Erzeugt die App-Icons in Resources/Assets.xcassets: AppIcon (Release) und
// das blaugraue AppIconDebug für den Testbau mit eigenem Datenbestand.
// Aufruf im Projektordner: swift Scripts/generate_app_icon.swift
import AppKit

let assetCatalog = "Resources/Assets.xcassets"

/// Name des Icon-Satzes und sein Farbverlauf (oben, unten).
let variants: [(name: String, colors: [NSColor])] = [
    ("AppIcon", [
        NSColor(red: 0.10, green: 0.78, blue: 0.62, alpha: 1),
        NSColor(red: 0.04, green: 0.42, blue: 0.62, alpha: 1)
    ]),
    ("AppIconDebug", [
        NSColor(red: 0.55, green: 0.64, blue: 0.75, alpha: 1),
        NSColor(red: 0.20, green: 0.29, blue: 0.42, alpha: 1)
    ])
]

/// Leere Bitmap mit `px`×`px` Pixeln, in die `draw` zeichnet.
func bitmap(px: Int, draw: (CGContext) -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw(NSGraphicsContext.current!.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

/// Zeichnet das Icon in Originalgröße (1024×1024 Pixel).
func drawIcon(_ ctx: CGContext, colors: [NSColor]) {

    // macOS-Raster: 824 pt große Fläche mit 100 pt Rand für den Schatten.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28,
                  color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.black.setFill()
    shape.fill()
    ctx.restoreGState()

    ctx.saveGState()
    shape.addClip()
    let gradient = NSGradient(colors: colors)!
    gradient.draw(in: body, angle: -60)
    // Sanfter Glanz im oberen Bereich.
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.22), .clear])!
        .draw(in: CGRect(x: 100, y: 512, width: 824, height: 412), angle: -90)
    ctx.restoreGState()

    // Zapfsäule (SF Symbol) in Weiß, mit leichtem Schatten.
    let config = NSImage.SymbolConfiguration(pointSize: 520, weight: .semibold)
    if let symbol = NSImage(systemSymbolName: "fuelpump.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let size = symbol.size
        let target = CGRect(x: 512 - size.width / 2, y: 512 - size.height / 2,
                            width: size.width, height: size.height)
        let tinted = NSImage(size: size, flipped: false) { rect in
            symbol.draw(in: rect)
            NSColor.white.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 20,
                      color: NSColor.black.withAlphaComponent(0.30).cgColor)
        tinted.draw(in: target)
        ctx.restoreGState()
    }
}

/// Verkleinert das Original auf `px` Pixel. Bewusst nicht jede Größe neu
/// zeichnen: AppKit verwendet dabei eine zuvor klein gerasterte Fassung des
/// SF Symbols weiter, die Zapfsäule wird dann in den größeren Stufen pixelig.
func scaled(_ master: CGImage, px: Int) -> Data {
    bitmap(px: px) { ctx in
        ctx.interpolationQuality = .high
        ctx.draw(master, in: CGRect(x: 0, y: 0, width: px, height: px))
    }.representation(using: .png, properties: [:])!
}

let sizes: [(pt: Int, scale: Int)] = [
    (16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2),
    (256, 1), (256, 2), (512, 1), (512, 2)
]
for variant in variants {
    let outDir = "\(assetCatalog)/\(variant.name).appiconset"
    try! FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
    let master = bitmap(px: 1024) { drawIcon($0, colors: variant.colors) }.cgImage!
    var images: [[String: String]] = []
    for (pt, scale) in sizes {
        let name = "icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"
        try! scaled(master, px: pt * scale)
            .write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
        images.append(["filename": name, "idiom": "mac", "scale": "\(scale)x", "size": "\(pt)x\(pt)"])
    }
    let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
    try! JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
        .write(to: URL(fileURLWithPath: "\(outDir)/Contents.json"))
    print("Icon erzeugt in \(outDir)")
}
