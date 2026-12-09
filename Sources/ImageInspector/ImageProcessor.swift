import CoreGraphics
import AppKit
import PanelDetection

public struct ProcessedComic {
    /// All panels stacked vertically, with optional header/footer.
    public let comics: NSImage
    /// Each detected panel on its own, in reading order (empty if no panels were detected).
    public let panels: [NSImage]
}

/// Detects comic panels (see `PanelDetector`), sorts them into reading order,
/// then stacks the cropped panels in a vertical column with optional header/footer.
public func processImage(_ input: NSImage, header: NSImage? = nil, footer: NSImage? = nil) -> ProcessedComic {
    guard let cgInput = input.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        return ProcessedComic(comics: input, panels: [])
    }

    let panelCrops: [CGImage] = PanelDetector.detectPanels(in: cgInput).compactMap { cgInput.cropping(to: $0) }
    guard !panelCrops.isEmpty else { return ProcessedComic(comics: input, panels: []) }
    let panels = panelCrops.map { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) }

    let padding     = 24
    let columnWidth = panelCrops.map(\.width).max()!

    let headerCrop = header.flatMap { scaledToWidth($0, width: columnWidth) }
    let footerCrop = footer.flatMap { scaledToWidth($0, width: columnWidth) }

    var allCrops: [CGImage] = []
    if let h = headerCrop { allCrops.append(h) }
    allCrops.append(contentsOf: panelCrops)
    if let f = footerCrop { allCrops.append(f) }

    let outputWidth  = allCrops.map(\.width).max()!
    let outputHeight = allCrops.map(\.height).reduce(0, +) + padding * (allCrops.count - 1)

    guard let context = CGContext(
        data: nil,
        width: outputWidth,
        height: outputHeight,
        bitsPerComponent: 8,
        bytesPerRow: outputWidth * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return ProcessedComic(comics: input, panels: panels) }

    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: outputWidth, height: outputHeight))

    var bottomY = outputHeight
    for crop in allCrops {
        bottomY -= crop.height
        let x = (outputWidth - crop.width) / 2
        context.draw(crop, in: CGRect(x: x, y: bottomY, width: crop.width, height: crop.height))
        bottomY -= padding
    }

    guard let result = context.makeImage() else { return ProcessedComic(comics: input, panels: panels) }
    return ProcessedComic(
        comics: NSImage(cgImage: result, size: NSSize(width: outputWidth, height: outputHeight)),
        panels: panels
    )
}

// MARK: - Scaling

/// Scales an NSImage to exactly `width` pixels wide, maintaining aspect ratio.
private func scaledToWidth(_ image: NSImage, width: Int) -> CGImage? {
    guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    guard cg.width != width else { return cg }
    let scale     = CGFloat(width) / CGFloat(cg.width)
    let newHeight = max(1, Int(CGFloat(cg.height) * scale))
    guard let ctx = CGContext(
        data: nil, width: width, height: newHeight,
        bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    ctx.interpolationQuality = .high
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: newHeight))
    return ctx.makeImage()
}
