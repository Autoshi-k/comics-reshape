import XCTest
import AppKit
import CoreGraphics
@testable import ImageInspector

/// End-to-end tests for `processImage`: detection + stacking the panels into one tall strip.
///
/// Pages are drawn in code (no comic assets). Each panel gets its own solid colour, so a test can
/// tell which panel ended up where by sampling pixels in the output.
final class StripBuilderTests: XCTestCase {

    typealias RGB = (r: UInt8, g: UInt8, b: UInt8)

    static let red: RGB = (200, 40, 40)
    static let green: RGB = (40, 160, 40)
    static let blue: RGB = (40, 40, 200)
    static let brown: RGB = (160, 100, 20)
    static let magenta: RGB = (200, 0, 200)
    static let cyan: RGB = (0, 180, 200)

    /// Padding `processImage` puts between stacked images.
    let gap = 24

    // MARK: - Drawing helpers

    /// A white page with black-bordered panels, each filled with its colour.
    /// Rects use a top-left origin, like the detector.
    private func page(width: Int, height: Int, panels: [(CGRect, RGB)]) -> NSImage {
        let ctx = context(width, height)
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        for (rect, color) in panels {
            // CGContext has a bottom-left origin.
            let r = CGRect(x: rect.minX, y: CGFloat(height) - rect.maxY, width: rect.width, height: rect.height)
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(r)
            ctx.setFillColor(cgColor(color))
            ctx.fill(r.insetBy(dx: 6, dy: 6))
        }
        return nsImage(ctx.makeImage()!)
    }

    private func solid(_ width: Int, _ height: Int, _ color: RGB) -> NSImage {
        let ctx = context(width, height)
        ctx.setFillColor(cgColor(color))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return nsImage(ctx.makeImage()!)
    }

    private func context(_ w: Int, _ h: Int) -> CGContext {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    private func cgColor(_ c: RGB) -> CGColor {
        CGColor(red: CGFloat(c.r) / 255, green: CGFloat(c.g) / 255, blue: CGFloat(c.b) / 255, alpha: 1)
    }

    private func nsImage(_ cg: CGImage) -> NSImage {
        NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    private func cg(_ image: NSImage) -> CGImage {
        image.cgImage(forProposedRect: nil, context: nil, hints: nil)!
    }

    private func size(_ image: NSImage) -> [Int] {
        let c = cg(image)
        return [c.width, c.height]
    }

    /// Colour of the pixel at (x, y), top-left origin.
    private func pixel(_ image: NSImage, x: Int, y: Int) -> RGB {
        let src = cg(image)
        let ctx = context(src.width, src.height)
        ctx.draw(src, in: CGRect(x: 0, y: 0, width: src.width, height: src.height))
        let data = ctx.data!.assumingMemoryBound(to: UInt8.self)
        let i = (y * src.width + x) * 4   // bitmap memory starts at the top row
        return (data[i], data[i + 1], data[i + 2])
    }

    /// Colour-space conversion shifts values a little, so pixels are matched to the nearest known colour.
    private static let palette: [(String, RGB)] = [
        ("red", red), ("green", green), ("blue", blue), ("brown", brown),
        ("magenta", magenta), ("cyan", cyan), ("white", (255, 255, 255)), ("black", (0, 0, 0)),
    ]

    private func name(of c: RGB) -> String {
        func dist(_ a: RGB) -> Int {
            let dr = Int(c.r) - Int(a.r), dg = Int(c.g) - Int(a.g), db = Int(c.b) - Int(a.b)
            return dr * dr + dg * dg + db * db
        }
        return Self.palette.min { dist($0.1) < dist($1.1) }!.0
    }

    private func assertColor(_ got: RGB, _ want: RGB, _ message: String,
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(name(of: got), name(of: want), "\(message): got \(got)", file: file, line: line)
    }

    /// The colours down the centre line of the strip, one per stacked block, given the block heights.
    private func blockColors(_ strip: NSImage, heights: [Int]) -> [RGB] {
        let x = size(strip)[0] / 2
        var top = 0
        return heights.map { h in
            defer { top += h + gap }
            return pixel(strip, x: x, y: top + h / 2)
        }
    }

    // MARK: - A 2x2 page

    /// Four 400x300 panels in a 2x2 grid: red, green on top; blue, brown below.
    private lazy var grid = page(width: 900, height: 700, panels: [
        (CGRect(x: 30, y: 30, width: 400, height: 300), Self.red),
        (CGRect(x: 470, y: 30, width: 400, height: 300), Self.green),
        (CGRect(x: 30, y: 370, width: 400, height: 300), Self.blue),
        (CGRect(x: 470, y: 370, width: 400, height: 300), Self.brown),
    ])

    func testGridBecomesFourPanelsInReadingOrder() {
        let result = processImage(grid)
        XCTAssertEqual(result.panels.count, 4)
        let colors = result.panels.map { p in pixel(p, x: size(p)[0] / 2, y: size(p)[1] / 2) }
        for (got, want) in zip(colors, [Self.red, Self.green, Self.blue, Self.brown]) {
            assertColor(got, want, "panel order")
        }
    }

    func testStripStacksPanelsTopToBottomWithGaps() {
        let result = processImage(grid)
        let heights = result.panels.map { size($0)[1] }
        let widths = result.panels.map { size($0)[0] }

        XCTAssertEqual(size(result.comics), [widths.max()!, heights.reduce(0, +) + gap * 3],
                       "no header/footer: the strip is just the panels and the gaps")
        let colors = blockColors(result.comics, heights: heights)
        for (i, (got, want)) in zip(colors, [Self.red, Self.green, Self.blue, Self.brown]).enumerated() {
            assertColor(got, want, "strip block \(i)")
        }
        // The gap between the first two panels is white.
        assertColor(pixel(result.comics, x: widths[0] / 2, y: heights[0] + gap / 2), (255, 255, 255), "gap")
    }

    func testPanelsKeepFullResolution() {
        let result = processImage(grid)
        for p in result.panels {
            let s = size(p)
            // The crop is the 400x300 panel plus at most a couple of pixels of margin; never downscaled.
            XCTAssertTrue((400...404).contains(s[0]) && (300...304).contains(s[1]), "panel size \(s)")
        }
    }

    // MARK: - Header and footer

    func testHeaderOnTopAndFooterAtBottomScaledToColumnWidth() {
        let header = solid(200, 50, Self.magenta)   // scaled up 2x-ish to the column width
        let footer = solid(1600, 400, Self.cyan)    // scaled down
        let result = processImage(grid, header: header, footer: footer)

        let column = result.panels.map { size($0)[0] }.max()!
        let headerH = 50 * column / 200
        let footerH = 400 * column / 1600
        let panelHeights = result.panels.map { size($0)[1] }
        let heights = [headerH] + panelHeights + [footerH]

        XCTAssertEqual(size(result.comics), [column, heights.reduce(0, +) + gap * 5])
        let colors = blockColors(result.comics, heights: heights)
        let want = [Self.magenta, Self.red, Self.green, Self.blue, Self.brown, Self.cyan]
        for (i, (got, w)) in zip(colors, want).enumerated() {
            assertColor(got, w, "block \(i)")
        }
        // The header spans the full column width.
        assertColor(pixel(result.comics, x: 1, y: headerH / 2), Self.magenta, "header left edge")
        assertColor(pixel(result.comics, x: column - 2, y: headerH / 2), Self.magenta, "header right edge")
    }

    func testHeaderOnly() {
        let result = processImage(grid, header: solid(400, 100, Self.magenta))
        let column = result.panels.map { size($0)[0] }.max()!
        let headerH = 100 * column / 400
        let heights = [headerH] + result.panels.map { size($0)[1] }
        XCTAssertEqual(size(result.comics)[1], heights.reduce(0, +) + gap * 4)
        let colors = blockColors(result.comics, heights: heights)
        assertColor(colors.first!, Self.magenta, "header first")
        assertColor(colors.last!, Self.brown, "last panel last")
    }

    func testFooterOnly() {
        let result = processImage(grid, footer: solid(400, 100, Self.cyan))
        let column = result.panels.map { size($0)[0] }.max()!
        let footerH = 100 * column / 400
        let heights = result.panels.map { size($0)[1] } + [footerH]
        XCTAssertEqual(size(result.comics)[1], heights.reduce(0, +) + gap * 4)
        let colors = blockColors(result.comics, heights: heights)
        assertColor(colors.first!, Self.red, "first panel first")
        assertColor(colors.last!, Self.cyan, "footer last")
    }

    // MARK: - Narrower panels

    func testNarrowerPanelsAreCentredNotStretched() {
        // A 300-wide panel above a 700-wide one.
        let p = page(width: 800, height: 700, panels: [
            (CGRect(x: 250, y: 30, width: 300, height: 300), Self.red),
            (CGRect(x: 50, y: 370, width: 700, height: 300), Self.blue),
        ])
        let result = processImage(p)
        XCTAssertEqual(result.panels.count, 2)
        let w0 = size(result.panels[0])[0], column = size(result.comics)[0]
        XCTAssertEqual(column, size(result.panels[1])[0], "column is as wide as the widest panel")
        let y = size(result.panels[0])[1] / 2
        let left = (column - w0) / 2
        assertColor(pixel(result.comics, x: left / 2, y: y), (255, 255, 255), "white margin left of narrow panel")
        assertColor(pixel(result.comics, x: column / 2, y: y), Self.red, "narrow panel centred")
        assertColor(pixel(result.comics, x: column - left / 2, y: y), (255, 255, 255), "white margin right")
    }

    // MARK: - No panels

    func testBlankPageReturnsWholePageAndNoPanels() {
        let blank = solid(600, 400, (255, 255, 255))
        let result = processImage(blank, header: solid(100, 20, Self.magenta), footer: solid(100, 20, Self.cyan))
        XCTAssertTrue(result.panels.isEmpty)
        XCTAssertEqual(size(result.comics), [600, 400], "the page itself, without header or footer")
    }
}
