/// Panel detection for comic pages, written against a plain RGBA pixel buffer so it has no
/// platform image dependencies and can be unit-tested anywhere Swift runs.
/// The CoreGraphics entry point the app uses lives in `PanelDetector+CoreGraphics.swift`.

/// An integer pixel rectangle with y = 0 at the top of the image.
public struct PanelRect: Equatable, Hashable, CustomStringConvertible {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    public var minX: Int { x }
    public var minY: Int { y }
    /// Exclusive right edge.
    public var maxX: Int { x + width }
    /// Exclusive bottom edge.
    public var maxY: Int { y + height }

    /// True if `other` lies entirely inside this rect.
    public func contains(_ other: PanelRect) -> Bool {
        other.minX >= minX && other.minY >= minY && other.maxX <= maxX && other.maxY <= maxY
    }

    public var description: String { "(x: \(x), y: \(y), w: \(width), h: \(height))" }
}

/// Which way panels within a row are read.
public enum ReadingDirection {
    /// Western comics: left to right within a row.
    case leftToRight
    /// Manga: right to left within a row.
    case rightToLeft
}

public enum PanelDetector {

    /// Fraction of full brightness (R+G+B) above which a pixel counts as page white.
    public static let whiteThreshold = 0.80

    /// Finds panels as black-bordered boxes on a white page.
    ///
    /// The white page background is flood-filled inward from the image edges; panel interiors
    /// are walled off by their borders, so whatever they contain is never reached. Everything
    /// left over is grouped into connected blobs, and each large-enough blob's bounding box is a panel.
    ///
    /// - Parameters:
    ///   - pixels: RGBA, 8 bits per channel, row 0 at the TOP of the image. Alpha is ignored, so
    ///     composite transparent images onto white first.
    ///   - bytesPerRow: Row stride in bytes (at least `width * 4`).
    /// - Returns: Panel bounding boxes in buffer coordinates, unsorted.
    public static func detectPanelBoxes(
        pixels: UnsafeBufferPointer<UInt8>,
        width: Int,
        height: Int,
        bytesPerRow: Int
    ) -> [PanelRect] {
        guard width > 0, height > 0, bytesPerRow >= width * 4, pixels.count >= bytesPerRow * (height - 1) + width * 4
        else { return [] }
        let count = width * height

        // Per-pixel state. Raw buffers keep the fills fast even in unoptimized debug builds.
        let ink: UInt8 = 0, white: UInt8 = 1, claimed: UInt8 = 2   // claimed = page background or already in a blob
        let state = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        let stack = UnsafeMutablePointer<Int>.allocate(capacity: count)   // a pixel is pushed at most once
        defer { state.deallocate(); stack.deallocate() }
        var top = 0

        let threshold = Int(whiteThreshold * 3 * 255)
        for y in 0..<height {
            for x in 0..<width {
                let i = y * bytesPerRow + x * 4
                state[y * width + x] = Int(pixels[i]) + Int(pixels[i+1]) + Int(pixels[i+2]) > threshold ? white : ink
            }
        }

        // 1. Flood-fill the white page background, starting from every white pixel on the image edge.
        var edge: [Int] = []
        for x in 0..<width  { edge.append(x); edge.append((height - 1) * width + x) }
        for y in 0..<height { edge.append(y * width); edge.append(y * width + width - 1) }
        for i in edge where state[i] == white { state[i] = claimed; stack[top] = i; top += 1 }
        while top > 0 {
            top -= 1
            let i = stack[top], x = i % width, y = i / width
            if x > 0,          state[i - 1] == white     { state[i - 1] = claimed;     stack[top] = i - 1;     top += 1 }
            if x < width - 1,  state[i + 1] == white     { state[i + 1] = claimed;     stack[top] = i + 1;     top += 1 }
            if y > 0,          state[i - width] == white { state[i - width] = claimed; stack[top] = i - width; top += 1 }
            if y < height - 1, state[i + width] == white { state[i + width] = claimed; stack[top] = i + width; top += 1 }
        }

        // 2. Group the remaining pixels (borders + panel contents) into 8-connected blobs.
        var boxes: [PanelRect] = []
        for start in 0..<count where state[start] != claimed {
            var minX = width, minY = height, maxX = 0, maxY = 0
            state[start] = claimed; stack[top] = start; top += 1
            while top > 0 {
                top -= 1
                let i = stack[top], x = i % width, y = i / width
                if x < minX { minX = x }; if x > maxX { maxX = x }
                if y < minY { minY = y }; if y > maxY { maxY = y }
                // Unrolled 8-neighbour visit (range loops are very slow in debug builds).
                let l = x > 0, r = x < width - 1, u = y > 0, d = y < height - 1
                if l      { let n = i - 1;         if state[n] != claimed { state[n] = claimed; stack[top] = n; top += 1 } }
                if r      { let n = i + 1;         if state[n] != claimed { state[n] = claimed; stack[top] = n; top += 1 } }
                if u      { let n = i - width;     if state[n] != claimed { state[n] = claimed; stack[top] = n; top += 1 } }
                if d      { let n = i + width;     if state[n] != claimed { state[n] = claimed; stack[top] = n; top += 1 } }
                if u && l { let n = i - width - 1; if state[n] != claimed { state[n] = claimed; stack[top] = n; top += 1 } }
                if u && r { let n = i - width + 1; if state[n] != claimed { state[n] = claimed; stack[top] = n; top += 1 } }
                if d && l { let n = i + width - 1; if state[n] != claimed { state[n] = claimed; stack[top] = n; top += 1 } }
                if d && r { let n = i + width + 1; if state[n] != claimed { state[n] = claimed; stack[top] = n; top += 1 } }
            }
            boxes.append(PanelRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))
        }

        // 3. Drop small blobs (page numbers, stray marks) and boxes nested inside another box.
        let minPanelPixels = min(width, height) / 12
        let large = boxes.filter { $0.width >= minPanelPixels && $0.height >= minPanelPixels }
        return large.filter { box in !large.contains { $0 != box && $0.contains(box) } }
    }

    /// Convenience overload for a byte array.
    public static func detectPanelBoxes(pixels: [UInt8], width: Int, height: Int, bytesPerRow: Int) -> [PanelRect] {
        pixels.withUnsafeBufferPointer {
            detectPanelBoxes(pixels: $0, width: width, height: height, bytesPerRow: bytesPerRow)
        }
    }

    /// Maps boxes found on a downscaled copy back to full-resolution coordinates, padding by one
    /// source pixel to keep the border intact and clamping to the source bounds.
    /// - Parameter scale: analysed size / source size (1 means no downscale).
    public static func scaledToSource(_ boxes: [PanelRect], scale: Double, sourceWidth: Int, sourceHeight: Int) -> [PanelRect] {
        let pad = (1 / scale).rounded(.up)
        return boxes.compactMap { box in
            let minX = max(0, Int((Double(box.minX) / scale - pad).rounded(.down)))
            let minY = max(0, Int((Double(box.minY) / scale - pad).rounded(.down)))
            let maxX = min(sourceWidth,  Int((Double(box.maxX) / scale + pad).rounded(.up)))
            let maxY = min(sourceHeight, Int((Double(box.maxY) / scale + pad).rounded(.up)))
            guard maxX > minX, maxY > minY else { return nil }
            return PanelRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        }
    }

    /// Orders panels row by row (top to bottom), then across each row in `direction`.
    ///
    /// A panel joins the current row if it starts above the bottom of every panel already in it,
    /// so a tall panel spanning two rows is read before the stacked panels beside it.
    public static func sortedInReadingOrder(_ rects: [PanelRect], direction: ReadingDirection = .leftToRight) -> [PanelRect] {
        var rows: [[PanelRect]] = []
        for rect in rects.sorted(by: { $0.minY < $1.minY }) {
            if let row = rows.last, rect.minY < row.map(\.maxY).min()! {
                rows[rows.count - 1].append(rect)
            } else {
                rows.append([rect])
            }
        }
        return rows.flatMap { row in
            switch direction {
            case .leftToRight: return row.sorted { $0.minX < $1.minX }
            case .rightToLeft: return row.sorted { $0.maxX > $1.maxX }
            }
        }
    }
}
