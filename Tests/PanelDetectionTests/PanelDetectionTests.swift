import XCTest
import PanelDetection

final class PanelDetectionTests: XCTestCase {

    /// Asserts each detected box matches the expected panel border, allowing `tolerance` px per edge.
    private func assertMatches(_ actual: [PanelRect], _ expected: [PanelRect], tolerance: Int = 2,
                               file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(actual.count, expected.count, "panel count; got \(actual)", file: file, line: line)
        for (a, e) in zip(actual, expected) {
            let ok = abs(a.minX - e.minX) <= tolerance && abs(a.minY - e.minY) <= tolerance
                  && abs(a.maxX - e.maxX) <= tolerance && abs(a.maxY - e.maxY) <= tolerance
            XCTAssertTrue(ok, "expected \(e), got \(a)", file: file, line: line)
        }
    }

    // MARK: Detection

    func testBlankPageHasNoPanels() {
        XCTAssertEqual(TestPage(width: 300, height: 300).detect(), [])
    }

    func testEmptyBufferHasNoPanels() {
        XCTAssertEqual(PanelDetector.detectPanelBoxes(pixels: [], width: 0, height: 0, bytesPerRow: 0), [])
    }

    func testDetectsTwoByTwoGrid() {
        var page = TestPage(width: 400, height: 400)
        let expected = [
            PanelRect(x: 20, y: 20, width: 170, height: 170), PanelRect(x: 210, y: 20, width: 170, height: 170),
            PanelRect(x: 20, y: 210, width: 170, height: 170), PanelRect(x: 210, y: 210, width: 170, height: 170),
        ]
        expected.forEach { page.panel($0) }
        assertMatches(PanelDetector.sortedInReadingOrder(page.detect()), expected, tolerance: 0)
    }

    func testSplashPageIsOnePanel() {
        var page = TestPage(width: 300, height: 400)
        let splash = PanelRect(x: 10, y: 10, width: 280, height: 360)
        page.panel(splash)
        assertMatches(page.detect(), [splash], tolerance: 0)
    }

    func testPageNumberAndStrayMarksAreIgnored() {
        var page = TestPage(width: 400, height: 400)
        let panel = PanelRect(x: 20, y: 20, width: 360, height: 330)
        page.panel(panel)
        page.fill(PanelRect(x: 195, y: 370, width: 10, height: 14), gray: 0)   // page number
        page.fill(PanelRect(x: 5, y: 385, width: 3, height: 3), gray: 30)      // speck
        assertMatches(page.detect(), [panel], tolerance: 0)
    }

    func testContentInsidePanelIsNotASeparatePanel() {
        // A large outlined box inside a panel (e.g. a big speech bubble or inset) must not become its own panel.
        var page = TestPage(width: 400, height: 400)
        let panel = PanelRect(x: 20, y: 20, width: 360, height: 360)
        page.panel(panel, withContent: false)
        page.panel(PanelRect(x: 80, y: 80, width: 200, height: 200), thickness: 2)
        assertMatches(page.detect(), [panel], tolerance: 0)
    }

    func testLightGrayPixelsCountAsPage() {
        // Off-white paper (above the white threshold) is page background, not ink.
        var page = TestPage(width: 300, height: 300)
        page.fill(PanelRect(x: 0, y: 0, width: 300, height: 300), gray: 230)
        let panel = PanelRect(x: 30, y: 30, width: 240, height: 240)
        page.panel(panel)
        assertMatches(page.detect(), [panel], tolerance: 0)
    }

    func testPanelsTouchingThePageEdgeAreDetected() {
        var page = TestPage(width: 300, height: 300)
        let left = PanelRect(x: 0, y: 0, width: 140, height: 300)
        let right = PanelRect(x: 160, y: 0, width: 140, height: 300)
        page.panel(left); page.panel(right)
        assertMatches(PanelDetector.sortedInReadingOrder(page.detect()), [left, right], tolerance: 0)
    }

    func testHonoursRowStride() {
        // Rows padded beyond width * 4 bytes, as CGContext may produce.
        var page = TestPage(width: 200, height: 200)
        let panel = PanelRect(x: 20, y: 20, width: 160, height: 160)
        page.panel(panel)
        let stride = 200 * 4 + 32
        var padded = [UInt8](repeating: 0, count: stride * 200)   // padding is black: must be ignored
        for y in 0..<200 {
            padded.replaceSubrange(y * stride ..< y * stride + 800, with: page.pixels[y * 800 ..< (y + 1) * 800])
        }
        let boxes = PanelDetector.detectPanelBoxes(pixels: padded, width: 200, height: 200, bytesPerRow: stride)
        assertMatches(boxes, [panel], tolerance: 0)
    }

    // MARK: Scaling back to source

    func testScaledToSourceWithoutDownscalePadsByOnePixel() {
        let box = PanelRect(x: 10, y: 20, width: 100, height: 50)
        XCTAssertEqual(
            PanelDetector.scaledToSource([box], scale: 1, sourceWidth: 500, sourceHeight: 500),
            [PanelRect(x: 9, y: 19, width: 102, height: 52)]
        )
    }

    func testScaledToSourceScalesAndClampsToBounds() {
        let box = PanelRect(x: 0, y: 10, width: 100, height: 90)   // touches the left and bottom edges
        let result = PanelDetector.scaledToSource([box], scale: 0.5, sourceWidth: 200, sourceHeight: 200)
        // 1 / 0.5 = 2 px of padding, clamped to the 200x200 source.
        XCTAssertEqual(result, [PanelRect(x: 0, y: 18, width: 200, height: 182)])
    }
}
