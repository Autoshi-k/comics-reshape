import XCTest
import PanelDetection

final class ReadingOrderTests: XCTestCase {

    // Panels named by position on a page; tests feed them in shuffled order.
    let topLeft     = PanelRect(x: 0,   y: 0,   width: 100, height: 100)
    let topRight    = PanelRect(x: 120, y: 0,   width: 100, height: 100)
    let bottomLeft  = PanelRect(x: 0,   y: 120, width: 100, height: 100)
    let bottomRight = PanelRect(x: 120, y: 120, width: 100, height: 100)

    func testEmpty() {
        XCTAssertEqual(PanelDetector.sortedInReadingOrder([]), [])
    }

    func testGridLeftToRight() {
        let shuffled = [bottomRight, topRight, bottomLeft, topLeft]
        XCTAssertEqual(PanelDetector.sortedInReadingOrder(shuffled), [topLeft, topRight, bottomLeft, bottomRight])
    }

    func testGridRightToLeft() {
        let shuffled = [bottomLeft, topLeft, bottomRight, topRight]
        XCTAssertEqual(PanelDetector.sortedInReadingOrder(shuffled, direction: .rightToLeft),
                       [topRight, topLeft, bottomRight, bottomLeft])
    }

    func testSlightlyMisalignedPanelsStayInOneRow() {
        // Hand-drawn borders rarely line up exactly; a panel starting a few px lower is still in the same row.
        let a = PanelRect(x: 0,   y: 4, width: 100, height: 100)
        let b = PanelRect(x: 120, y: 0, width: 100, height: 96)
        XCTAssertEqual(PanelDetector.sortedInReadingOrder([b, a]), [a, b])
    }

    func testTallPanelIsReadBeforeTheStackBesideIt() {
        let tallLeft = PanelRect(x: 0, y: 0, width: 100, height: 220)
        XCTAssertEqual(PanelDetector.sortedInReadingOrder([bottomRight, topRight, tallLeft]),
                       [tallLeft, topRight, bottomRight])
    }

    func testTallPanelOnTheRightInManga() {
        let tallRight = PanelRect(x: 120, y: 0, width: 100, height: 220)
        XCTAssertEqual(PanelDetector.sortedInReadingOrder([bottomLeft, tallRight, topLeft], direction: .rightToLeft),
                       [tallRight, topLeft, bottomLeft])
    }

    func testVerticalStripIsTopToBottom() {
        let strip = (0..<4).map { PanelRect(x: 0, y: $0 * 120, width: 300, height: 100) }
        XCTAssertEqual(PanelDetector.sortedInReadingOrder(strip.reversed()), strip)
        XCTAssertEqual(PanelDetector.sortedInReadingOrder(strip.reversed(), direction: .rightToLeft), strip)
    }

    func testDetectedGridComesOutInReadingOrder() {
        var page = TestPage(width: 240, height: 240)
        for r in [topLeft, topRight, bottomLeft, bottomRight] {
            page.panel(PanelRect(x: r.x + 10, y: r.y + 10, width: r.width, height: r.height))
        }
        let ordered = PanelDetector.sortedInReadingOrder(page.detect())
        XCTAssertEqual(ordered.map(\.x), [10, 130, 10, 130])
        XCTAssertEqual(ordered.map(\.y), [10, 10, 130, 130])
    }
}
