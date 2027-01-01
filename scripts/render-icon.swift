// Renders assets/icon.svg (the editable icon source) to assets/icon.png at 1024x1024.
// Usage: swift scripts/render-icon.swift [input.svg] [output.png]
import AppKit

let args = CommandLine.arguments
let input = args.count > 1 ? args[1] : "assets/icon.svg"
let output = args.count > 2 ? args[2] : "assets/icon.png"
guard let image = NSImage(contentsOfFile: input) else {
    FileHandle.standardError.write("could not read \(input)\n".data(using: .utf8)!)
    exit(1)
}

let size = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .high
image.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
NSGraphicsContext.current = nil

try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
print("wrote \(output)")
