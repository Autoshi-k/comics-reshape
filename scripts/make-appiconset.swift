// Regenerates the Xcode app icon set (App/Assets.xcassets/AppIcon.appiconset/icon_*.png) from
// assets/icon.png. Run it after changing the icon.
// Usage: swift scripts/make-appiconset.swift [icon.png] [AppIcon.appiconset]
import AppKit

let args = CommandLine.arguments
let input = args.count > 1 ? args[1] : "assets/icon.png"
let output = args.count > 2 ? args[2] : "App/Assets.xcassets/AppIcon.appiconset"
guard let source = NSImage(contentsOfFile: input) else {
    FileHandle.standardError.write("could not read \(input)\n".data(using: .utf8)!)
    exit(1)
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        source.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.current = nil
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try rep.representation(using: .png, properties: [:])!
            .write(to: URL(fileURLWithPath: "\(output)/\(name)"))
        print("wrote \(name) (\(pixels)x\(pixels))")
    }
}
