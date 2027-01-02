import XCTest
import AppKit
import CoreGraphics
@testable import ImageInspector

final class PlatformPresetTests: XCTestCase {

    // MARK: - Preset data

    func testPresetIdsAreUnchanged() {
        XCTAssertEqual(PlatformPreset.all.map(\.id), [
            "webtoon+instagram-square",
            "webtoon+instagram-portrait",
            "webtoon",
            "instagram-square",
            "instagram-portrait",
        ])
    }

    func testPickerNamesAreGenericAndBrandFree() {
        XCTAssertEqual(PlatformPreset.all.map(\.name), [
            "Vertical strip + square posts",
            "Vertical strip + portrait posts",
            "Vertical strip",
            "Square posts (1:1)",
            "Portrait posts (4:5)",
        ])
        for preset in PlatformPreset.all {
            XCTAssertFalse(preset.name.localizedCaseInsensitiveContains("webtoon"), preset.name)
            XCTAssertFalse(preset.name.localizedCaseInsensitiveContains("instagram"), preset.name)
        }
    }

    func testDefaultIsStripPlusSquarePosts() {
        XCTAssertEqual(PlatformPreset.default.id, "webtoon+instagram-square")
        XCTAssertEqual(PlatformPreset.preset(withID: "no-such-platform"), .default)
    }

    func testStripIsStripOnlyAndPostsArePanelsOnly() {
        XCTAssertEqual(PlatformPreset.preset(withID: "webtoon").exports.map(\.content), [.strip])
        XCTAssertEqual(PlatformPreset.preset(withID: "instagram-square").exports.map(\.content), [.singlePanels])
        XCTAssertEqual(PlatformPreset.preset(withID: "instagram-portrait").exports.map(\.content), [.singlePanels])
        XCTAssertEqual(PlatformPreset.default.exports.map(\.content), [.strip, .singlePanels])
    }

    // MARK: - Geometry

    func testSquarePanelIsLetterboxedOnPortraitPost() {
        let l = exportLayout(sourceWidth: 1000, sourceHeight: 1000, spec: .portraitPost)
        XCTAssertEqual(l.canvasWidth, 1080)
        XCTAssertEqual(l.canvasHeight, 1350)
        XCTAssertEqual(l.artRect, CGRect(x: 40, y: 175, width: 1000, height: 1000))
    }

    func testWideAndTallPanelsOnSquarePost() {
        let wide = exportLayout(sourceWidth: 1000, sourceHeight: 500, spec: .squarePost)
        XCTAssertEqual(wide.artRect, CGRect(x: 40, y: 290, width: 1000, height: 500))
        let tall = exportLayout(sourceWidth: 500, sourceHeight: 1000, spec: .squarePost)
        XCTAssertEqual(tall.artRect, CGRect(x: 290, y: 40, width: 500, height: 1000))
    }

    func testVerticalStripIs800WideAndGrowsHeight() {
        let down = exportLayout(sourceWidth: 1200, sourceHeight: 6000, spec: .verticalStrip)
        XCTAssertEqual([down.canvasWidth, down.canvasHeight], [800, 4000])
        let up = exportLayout(sourceWidth: 400, sourceHeight: 1000, spec: .verticalStrip)
        XCTAssertEqual([up.canvasWidth, up.canvasHeight], [800, 2000])
    }

    /// Never lose content: for every spec the artwork sits fully inside the canvas, undistorted.
    func testArtworkNeverCroppedOrDistorted() {
        let sizes = [(100, 100), (1080, 1350), (500, 6000), (6000, 500), (1, 1), (3000, 2999)]
        for spec in [ExportSpec.verticalStrip, .squarePost, .portraitPost] {
            for (w, h) in sizes {
                let l = exportLayout(sourceWidth: w, sourceHeight: h, spec: spec)
                let canvas = CGRect(x: 0, y: 0, width: l.canvasWidth, height: l.canvasHeight)
                XCTAssertTrue(canvas.contains(l.artRect), "\(spec.fileStem) crops a \(w)x\(h) image")
                // Check the shorter side against the longer one: rounding the short side to whole
                // pixels moves it by up to 0.5, which the aspect ratio would magnify on the long side.
                if w >= h {
                    let expectedH = l.artRect.width * CGFloat(h) / CGFloat(w)
                    XCTAssertEqual(l.artRect.height, expectedH, accuracy: 1.0, "\(spec.fileStem) distorts a \(w)x\(h) image")
                } else {
                    let expectedW = l.artRect.height * CGFloat(w) / CGFloat(h)
                    XCTAssertEqual(l.artRect.width, expectedW, accuracy: 1.0, "\(spec.fileStem) distorts a \(w)x\(h) image")
                }
            }
        }
    }

    // MARK: - Which files a download writes (4 panels + opening + closing)

    private func image(_ w: Int, _ h: Int) -> NSImage {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let cg = ctx.makeImage()!
        return NSImage(cgImage: cg, size: NSSize(width: w, height: h))
    }

    private func size(_ file: ExportFile) -> [Int] {
        let cg = file.image.cgImage(forProposedRect: nil, context: nil, hints: nil)!
        return [cg.width, cg.height]
    }

    /// Stand-in for processImage output: a stacked strip (opening + 4 panels + closing) and the 4 panels.
    private lazy var fourPanelComic = ProcessedComic(
        comics: image(600, 3000),
        panels: (0..<4).map { _ in image(600, 400) })

    func testSquarePostsDownloadOnlyTheFourPanels() {
        let files = renderExports(fourPanelComic, page: image(1200, 800), preset: .preset(withID: "instagram-square"))
        XCTAssertEqual(files.map(\.name), ["1", "2", "3", "4"])
        XCTAssertTrue(files.allSatisfy { size($0) == [1080, 1080] })
    }

    func testVerticalStripDownloadsOnlyOneStrip() {
        let files = renderExports(fourPanelComic, page: image(1200, 800), preset: .preset(withID: "webtoon"))
        XCTAssertEqual(files.map(\.name), ["strip"])
        XCTAssertEqual(size(files[0]), [800, 4000])
    }

    func testCombinedDownloadsStripAndFourSquarePanels() {
        let files = renderExports(fourPanelComic, page: image(1200, 800), preset: .default)
        XCTAssertEqual(files.map(\.name), ["strip", "1", "2", "3", "4"])
        XCTAssertEqual(size(files[0]), [800, 4000])
        XCTAssertTrue(files.dropFirst().allSatisfy { size($0) == [1080, 1080] })
    }

    func testPostsFallBackToWholePageWhenNoPanelsDetected() {
        let page = image(1200, 800)
        let files = renderExports(ProcessedComic(comics: page, panels: []), page: page,
                                  preset: .preset(withID: "instagram-portrait"))
        XCTAssertEqual(files.map(\.name), ["1"])
        XCTAssertEqual(size(files[0]), [1080, 1350])
    }
}
