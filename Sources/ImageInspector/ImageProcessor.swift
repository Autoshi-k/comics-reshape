import CoreGraphics
import AppKit
// The Swift package builds PanelDetection as its own module. The Xcode app project (App/) compiles
// those files straight into the app, so there is no separate module to import there.
#if canImport(PanelDetection)
import PanelDetection
#endif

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

// MARK: - Platform exports

/// One file a download writes.
public struct ExportFile: Sendable {
    /// File name without extension, e.g. "webtoon" or "3".
    public let name: String
    public let image: NSImage
}

/// Produces every file the preset asks for, from the full-resolution processor output.
///
/// - A `.strip` spec uses `processed.comics` (opening panel, panels, closing panel) and gives one file.
/// - A `.singlePanels` spec uses each detected panel on its own and gives one file per panel.
///   If detection found no panels, the whole page is exported as one image rather than nothing.
public func renderExports(_ processed: ProcessedComic, page: NSImage, preset: PlatformPreset) -> [ExportFile] {
    preset.exports.flatMap { spec -> [ExportFile] in
        switch spec.content {
        case .strip:
            return [ExportFile(name: spec.fileStem, image: render(processed.comics, to: spec))]
        case .singlePanels:
            let sources = processed.panels.isEmpty ? [page] : processed.panels
            return sources.enumerated().map { index, panel in
                ExportFile(name: "\(spec.fileStem)\(index + 1)", image: render(panel, to: spec))
            }
        }
    }
}

/// Fits `image` onto the canvas described by `spec`.
///
/// The artwork is scaled uniformly so it fits inside the canvas minus the spec's padding,
/// then centred; leftover space is filled with the spec's background (letterboxing).
/// Nothing is ever cropped. A spec with no height gives a fixed-width image of whatever height it needs.
public func render(_ image: NSImage, to spec: ExportSpec) -> NSImage {
    guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
          cg.width > 0, cg.height > 0
    else { return image }

    let layout = exportLayout(sourceWidth: cg.width, sourceHeight: cg.height, spec: spec)
    if layout.canvasWidth == cg.width, layout.canvasHeight == cg.height,
       layout.artRect == CGRect(x: 0, y: 0, width: cg.width, height: cg.height) {
        return image   // already the right size: avoid a needless resample
    }

    guard let ctx = CGContext(
        data: nil,
        width: layout.canvasWidth, height: layout.canvasHeight,
        bitsPerComponent: 8, bytesPerRow: layout.canvasWidth * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return image }

    ctx.setFillColor(spec.background.cgColor)
    ctx.fill(CGRect(x: 0, y: 0, width: layout.canvasWidth, height: layout.canvasHeight))
    ctx.interpolationQuality = .high
    ctx.draw(cg, in: layout.artRect)

    guard let result = ctx.makeImage() else { return image }
    return NSImage(cgImage: result, size: NSSize(width: result.width, height: result.height))
}

/// Canvas size and where the artwork goes on it. Pure geometry, kept separate so it is easy to test.
struct ExportLayout: Equatable {
    let canvasWidth: Int
    let canvasHeight: Int
    let artRect: CGRect
}

func exportLayout(sourceWidth: Int, sourceHeight: Int, spec: ExportSpec) -> ExportLayout {
    let srcW = CGFloat(sourceWidth), srcH = CGFloat(sourceHeight)
    let pad  = CGFloat(max(0, spec.padding))

    let availW = max(1, CGFloat(spec.width) - 2 * pad)
    let scale: CGFloat
    if let height = spec.height {
        let availH = max(1, CGFloat(height) - 2 * pad)
        scale = min(availW / srcW, availH / srcH)
    } else {
        scale = availW / srcW
    }

    let artW = max(1, (srcW * scale).rounded())
    let artH = max(1, (srcH * scale).rounded())
    let canvasW = spec.width
    let canvasH = spec.height ?? Int(artH + 2 * pad)

    let x = ((CGFloat(canvasW) - artW) / 2).rounded(.down)
    let y = ((CGFloat(canvasH) - artH) / 2).rounded(.down)
    return ExportLayout(
        canvasWidth: canvasW,
        canvasHeight: canvasH,
        artRect: CGRect(x: x, y: y, width: artW, height: artH)
    )
}
