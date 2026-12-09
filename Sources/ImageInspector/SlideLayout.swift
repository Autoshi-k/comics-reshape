import Foundation
import CoreGraphics

// MARK: - Output layouts (data, not code paths)

/// How the processed comic is exported.
public enum OutputLayout: String, CaseIterable, Identifiable {
    /// One tall image with every panel stacked vertically.
    case strip
    /// Instagram feed carousel, 4:5 portrait slides.
    case carousel4x5
    /// Stories / Reels / TikTok, 9:16 slides.
    case carousel9x16

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .strip:        return "Strip"
        case .carousel4x5:  return "Carousel 4:5"
        case .carousel9x16: return "Carousel 9:16"
        }
    }

    /// Slide aspect ratio as (width, height), or nil for the single strip.
    public var slideRatio: (width: Int, height: Int)? {
        switch self {
        case .strip:        return nil
        case .carousel4x5:  return (4, 5)
        case .carousel9x16: return (9, 16)
        }
    }
}

// MARK: - Packing

/// Where one item (header, panel or footer) lands on a slide.
public struct SlidePlacement: Equatable {
    /// Index into the items passed to `packIntoSlides`.
    public let item: Int
    /// Destination rect on the slide, y = 0 at the TOP.
    public let rect: CGRect
}

public struct SlidePlan: Equatable {
    public let slideSize: CGSize
    /// One entry per slide, items in reading order.
    public let slides: [[SlidePlacement]]
}

/// Packs items (in reading order) into as few fixed-ratio slides as possible without ever
/// splitting an item across two slides.
///
/// - The slide width is the widest item plus side margins, so the source resolution is kept;
///   the height follows from the ratio.
/// - Items are never upscaled. An item taller than a slide's content area is scaled down to fit.
/// - Items are filled greedily in order (which gives the minimum slide count when order is fixed),
///   then each slide's stack is centred vertically.
public func packIntoSlides(
    itemSizes: [CGSize],
    ratio: (width: Int, height: Int),
    margin: CGFloat = 48,
    spacing: CGFloat = 24
) -> SlidePlan {
    guard !itemSizes.isEmpty, ratio.width > 0, ratio.height > 0 else {
        return SlidePlan(slideSize: .zero, slides: [])
    }

    let contentWidth  = itemSizes.map(\.width).max()!
    let slideWidth    = (contentWidth + 2 * margin).rounded()
    let slideHeight   = (slideWidth * CGFloat(ratio.height) / CGFloat(ratio.width)).rounded()
    let contentHeight = slideHeight - 2 * margin

    // Size each item will be drawn at: native size, shrunk only if it can't fit a slide on its own.
    let drawSizes: [CGSize] = itemSizes.map { size in
        guard size.width > 0, size.height > 0 else { return .zero }
        let scale = min(1, contentWidth / size.width, contentHeight / size.height)
        return CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
    }

    // Greedy fill in reading order.
    var groups: [[Int]] = []
    var current: [Int] = []
    var used: CGFloat = 0
    for (index, size) in drawSizes.enumerated() {
        let needed = current.isEmpty ? size.height : used + spacing + size.height
        if !current.isEmpty && needed > contentHeight {
            groups.append(current)
            current = [index]
            used = size.height
        } else {
            current.append(index)
            used = needed
        }
    }
    if !current.isEmpty { groups.append(current) }

    // Lay out each slide: items stacked, horizontally centred, the whole stack vertically centred.
    let slides: [[SlidePlacement]] = groups.map { group in
        let stackHeight = group.map { drawSizes[$0].height }.reduce(0, +) + spacing * CGFloat(group.count - 1)
        var y = ((slideHeight - stackHeight) / 2).rounded()
        return group.map { index in
            let size = drawSizes[index]
            let x = ((slideWidth - size.width) / 2).rounded()
            defer { y += size.height + spacing }
            return SlidePlacement(item: index, rect: CGRect(x: x, y: y, width: size.width, height: size.height))
        }
    }

    return SlidePlan(slideSize: CGSize(width: slideWidth, height: slideHeight), slides: slides)
}

// MARK: - Rendering

/// Draws each slide of `plan` on a white background.
func renderSlides(_ plan: SlidePlan, items: [CGImage]) -> [CGImage] {
    let width  = Int(plan.slideSize.width)
    let height = Int(plan.slideSize.height)
    guard width > 0, height > 0 else { return [] }

    return plan.slides.compactMap { placements in
        guard let ctx = CGContext(
            data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.interpolationQuality = .high
        for placement in placements {
            // Placements use y = 0 at the top; CGContext draws with y = 0 at the bottom.
            let r = placement.rect
            ctx.draw(items[placement.item], in: CGRect(x: r.minX, y: CGFloat(height) - r.maxY, width: r.width, height: r.height))
        }
        return ctx.makeImage()
    }
}
