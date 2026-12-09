import XCTest
import CoreGraphics
@testable import ImageInspector

final class SlideLayoutTests: XCTestCase {
    private let wide = CGSize(width: 1000, height: 400)

    func testFourByFivePacksInReadingOrderWithoutSplitting() {
        let plan = packIntoSlides(itemSizes: Array(repeating: wide, count: 4), ratio: (4, 5))

        // 1000 wide + 2 × 48 margin; height follows the 4:5 ratio.
        XCTAssertEqual(plan.slideSize, CGSize(width: 1096, height: 1370))
        // Content height 1274 fits three 400px panels (3 × 400 + 2 × 24 = 1248), not four.
        XCTAssertEqual(plan.slides.map { $0.map(\.item) }, [[0, 1, 2], [3]])
        assertEveryItemPlacedOnceInOrder(plan, count: 4)
        assertInsideSlides(plan)
    }

    func testNineBySixteenFitsMoreOnOneSlide() {
        let plan = packIntoSlides(itemSizes: Array(repeating: wide, count: 4), ratio: (9, 16))

        XCTAssertEqual(plan.slideSize, CGSize(width: 1096, height: 1948))
        XCTAssertEqual(plan.slides.map { $0.map(\.item) }, [[0, 1, 2, 3]])
        assertInsideSlides(plan)
    }

    func testOversizedPanelIsScaledDownOntoItsOwnSlide() {
        let sizes = [wide, CGSize(width: 1000, height: 3000), CGSize(width: 500, height: 200)]
        let plan = packIntoSlides(itemSizes: sizes, ratio: (4, 5))

        XCTAssertEqual(plan.slides.map { $0.map(\.item) }, [[0], [1], [2]])
        let tall = plan.slides[1][0].rect
        XCTAssertEqual(tall.height, 1274)                       // exactly the content height
        XCTAssertEqual(tall.width / tall.height, 1000.0 / 3000.0, accuracy: 0.01)  // aspect kept
        assertInsideSlides(plan)
    }

    func testNarrowPanelsAreNotUpscaledAndAreCentred() {
        let plan = packIntoSlides(itemSizes: [wide, CGSize(width: 500, height: 200)], ratio: (4, 5))
        let narrow = plan.slides[0][1].rect

        XCTAssertEqual(narrow.size, CGSize(width: 500, height: 200))
        XCTAssertEqual(narrow.midX, plan.slideSize.width / 2, accuracy: 1)
    }

    func testStackIsVerticallyCentred() {
        let plan = packIntoSlides(itemSizes: [wide], ratio: (4, 5))
        let rect = plan.slides[0][0].rect

        XCTAssertEqual(rect.minY, plan.slideSize.height - rect.maxY, accuracy: 1)
    }

    func testEmptyInputGivesNoSlides() {
        XCTAssertTrue(packIntoSlides(itemSizes: [], ratio: (4, 5)).slides.isEmpty)
    }

    func testStripLayoutHasNoSlideRatio() {
        XCTAssertNil(OutputLayout.strip.slideRatio)
        XCTAssertNotNil(OutputLayout.carousel4x5.slideRatio)
        XCTAssertNotNil(OutputLayout.carousel9x16.slideRatio)
    }

    // MARK: - Helpers

    private func assertEveryItemPlacedOnceInOrder(_ plan: SlidePlan, count: Int, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(plan.slides.flatMap { $0.map(\.item) }, Array(0..<count), file: file, line: line)
    }

    /// Every item is drawn whole, inside the slide bounds, so no panel is ever cut.
    private func assertInsideSlides(_ plan: SlidePlan, file: StaticString = #filePath, line: UInt = #line) {
        let bounds = CGRect(origin: .zero, size: plan.slideSize)
        for slide in plan.slides {
            for placement in slide {
                XCTAssertTrue(bounds.contains(placement.rect), "\(placement) is outside the slide", file: file, line: line)
            }
        }
    }
}
