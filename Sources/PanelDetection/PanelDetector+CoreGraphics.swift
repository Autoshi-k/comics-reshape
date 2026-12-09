#if canImport(CoreGraphics)
import CoreGraphics

extension PanelRect {
    public var cgRect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}

extension PanelDetector {

    /// Pages larger than this on their longest side are analysed on a downscaled copy for speed.
    public static let maxAnalysisSide = 2000

    /// Detects panels on a page image.
    /// - Returns: Panel rects in reading order, in CGImage coordinates (y = 0 at top), full resolution.
    public static func detectPanels(in image: CGImage, direction: ReadingDirection = .leftToRight) -> [CGRect] {
        let scale  = min(1.0, Double(maxAnalysisSide) / Double(max(image.width, image.height)))
        let width  = max(1, Int((Double(image.width)  * scale).rounded()))
        let height = max(1, Int((Double(image.height) * scale).rounded()))

        guard let ctx = CGContext(
            data: nil,
            width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return [] }
        // Transparent areas count as white page, not black.
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = ctx.data else { return [] }

        // Buffer row 0 is the TOP of the image, so buffer coordinates match CGImage coordinates.
        let bytesPerRow = ctx.bytesPerRow
        let pixels = UnsafeBufferPointer(
            start: data.bindMemory(to: UInt8.self, capacity: bytesPerRow * height),
            count: bytesPerRow * height
        )
        let boxes    = detectPanelBoxes(pixels: pixels, width: width, height: height, bytesPerRow: bytesPerRow)
        let fullRes  = scaledToSource(boxes, scale: scale, sourceWidth: image.width, sourceHeight: image.height)
        return sortedInReadingOrder(fullRes, direction: direction).map(\.cgRect)
    }
}
#endif
