import XCTest
import CoreGraphics
@testable import ImageInspector

final class PlatformPresetTests: XCTestCase {

    private func preset(_ id: String) -> PlatformPreset {
        let p = PlatformPreset.preset(withID: id)
        XCTAssertEqual(p.id, id, "missing built-in preset \(id)")
        return p
    }

    func testPresetIDsAreUnique() {
        let ids = PlatformPreset.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testUnknownIDFallsBackToOriginal() {
        XCTAssertEqual(PlatformPreset.preset(withID: "no-such-platform"), .original)
        XCTAssertTrue(PlatformPreset.original.isPassthrough)
    }

    func testSquareArtIsLetterboxedOnInstagramPortrait() {
        let l = presetLayout(sourceWidth: 2000, sourceHeight: 2000, preset: preset("instagram-portrait"))
        XCTAssertEqual(l.canvasWidth, 1080)
        XCTAssertEqual(l.canvasHeight, 1350)
        XCTAssertEqual(l.artRect, CGRect(x: 40, y: 175, width: 1000, height: 1000))
    }

    func testWideArtIsCenteredVerticallyOnStories() {
        let l = presetLayout(sourceWidth: 1000, sourceHeight: 500, preset: preset("stories"))
        XCTAssertEqual(l.canvasWidth, 1080)
        XCTAssertEqual(l.canvasHeight, 1920)
        XCTAssertEqual(l.artRect, CGRect(x: 60, y: 720, width: 960, height: 480))
    }

    func testWebtoonStripKeepsWidthAndGrowsHeight() {
        let l = presetLayout(sourceWidth: 1000, sourceHeight: 4000, preset: preset("webtoon-strip"))
        XCTAssertEqual(l.canvasWidth, 800)
        XCTAssertEqual(l.canvasHeight, 3200)
        XCTAssertEqual(l.artRect, CGRect(x: 0, y: 0, width: 800, height: 3200))
    }

    func testBannerFitsHeight() {
        let l = presetLayout(sourceWidth: 3000, sourceHeight: 1000, preset: preset("wide-banner"))
        XCTAssertEqual(l.canvasWidth, 1500)
        XCTAssertEqual(l.canvasHeight, 500)
        XCTAssertEqual(l.artRect, CGRect(x: 60, y: 20, width: 1380, height: 460))
    }

    /// Never lose content: for every preset the artwork must sit fully inside the canvas.
    func testArtworkNeverCropped() {
        let sizes = [(100, 100), (1080, 1350), (500, 6000), (6000, 500), (1, 1), (3000, 2999)]
        for preset in PlatformPreset.all {
            for (w, h) in sizes {
                let l = presetLayout(sourceWidth: w, sourceHeight: h, preset: preset)
                let canvas = CGRect(x: 0, y: 0, width: l.canvasWidth, height: l.canvasHeight)
                XCTAssertTrue(canvas.contains(l.artRect), "\(preset.id) crops a \(w)x\(h) image")
                // Aspect ratio is preserved to within one pixel of rounding.
                let expectedH = l.artRect.width * CGFloat(h) / CGFloat(w)
                XCTAssertEqual(l.artRect.height, expectedH, accuracy: 1.0, "\(preset.id) distorts a \(w)x\(h) image")
            }
        }
    }
}
