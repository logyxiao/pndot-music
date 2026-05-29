import AppKit

let root = FileManager.default.currentDirectoryPath
let sourcePath = "\(root)/tmp/pndot-logo-timedot-style/pndot-logo-timedot-style.png"
guard let source = NSImage(contentsOfFile: sourcePath) else {
    fatalError("Cannot read source image")
}

func saveIcon(size: Int, insetRatio: CGFloat, output: String) {
    let rep = NSBitmapImageRep(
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
    )!
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high

    NSColor.clear.setFill()
    CGRect(x: 0, y: 0, width: size, height: size).fill()

    let inset = CGFloat(size) * insetRatio
    let rect = CGRect(x: inset, y: inset, width: CGFloat(size) - inset * 2, height: CGFloat(size) - inset * 2)
    let radius = rect.width * 0.205
    let clip = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    clip.addClip()
    source.draw(in: rect)

    NSGraphicsContext.restoreGraphicsState()

    let data = rep.representation(using: .png, properties: [:])!
    try! data.write(to: URL(fileURLWithPath: output))
}

let appIconDir = "\(root)/pndot-music/Assets.xcassets/AppIcon.appiconset"
let files: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, size) in files {
    saveIcon(size: size, insetRatio: 0.075, output: "\(appIconDir)/\(name)")
}

saveIcon(size: 512, insetRatio: 0.075, output: "\(root)/pndot-music/Assets.xcassets/AppIconLight.imageset/light_icon_512x512.png")
saveIcon(size: 1024, insetRatio: 0.075, output: "\(root)/pndot-music/Assets.xcassets/AppIconLight.imageset/light_icon_512x512@2x.png")
saveIcon(size: 512, insetRatio: 0.075, output: "\(root)/pndot-music/Assets.xcassets/AppIconDark.imageset/dark_icon_512x512.png")
saveIcon(size: 1024, insetRatio: 0.075, output: "\(root)/pndot-music/Assets.xcassets/AppIconDark.imageset/dark_icon_512x512@2x.png")
saveIcon(size: 1024, insetRatio: 0.045, output: "\(root)/pndot-music/Assets.xcassets/Logo.imageset/pndot-music-logo-symbol.png")
