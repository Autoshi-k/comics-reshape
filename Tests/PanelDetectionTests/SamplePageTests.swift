import XCTest
import Foundation
import PanelDetection
#if canImport(ImageIO)
import ImageIO
#endif

/// Runs detection on the pages in samples/ and checks them against samples/manifest.json.
/// Regenerate both with `python3 scripts/make-samples.py`.
final class SamplePageTests: XCTestCase {

    struct Manifest: Decodable {
        struct Rect: Decodable { let x, y, width, height: Int }
        struct Page: Decodable {
            let file: String
            let description: String
            let leftToRight: [Rect]
            let rightToLeft: [Rect]
            /// Direction name ("leftToRight" / "rightToLeft") -> tracking issue, for known-wrong results.
            let knownIssues: [String: String]
        }
        let pages: [Page]
    }

    static let samplesDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("samples")

    func loadManifest() throws -> Manifest {
        let data = try Data(contentsOf: Self.samplesDir.appendingPathComponent("manifest.json"))
        return try JSONDecoder().decode(Manifest.self, from: data)
    }

    func testManifestListsExistingPages() throws {
        let manifest = try loadManifest()
        XCTAssertFalse(manifest.pages.isEmpty)
        for page in manifest.pages {
            let path = Self.samplesDir.appendingPathComponent(page.file).path
            XCTAssertTrue(FileManager.default.fileExists(atPath: path), "missing \(page.file)")
            XCTAssertEqual(page.leftToRight.count, page.rightToLeft.count, page.file)
        }
    }

    func testSamplePagesLeftToRight() throws {
        try checkSamples(direction: .leftToRight, name: "leftToRight") { $0.leftToRight }
    }

    func testSamplePagesRightToLeft() throws {
        try checkSamples(direction: .rightToLeft, name: "rightToLeft") { $0.rightToLeft }
    }

    #if canImport(ImageIO)
    private func check(_ page: Manifest.Page, direction: ReadingDirection, want: [Manifest.Rect]) {
        let url = Self.samplesDir.appendingPathComponent(page.file)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return XCTFail("could not decode \(page.file)")
        }
        let found = PanelDetector.detectPanels(in: image, direction: direction)
        XCTAssertEqual(found.count, want.count, "\(page.file): \(page.description) Found \(found)")
        for (f, w) in zip(found, want) {
            // Detection pads each panel by 1 px so the border is kept whole.
            let ok = abs(Int(f.minX) - w.x) <= 2 && abs(Int(f.minY) - w.y) <= 2
                  && abs(Int(f.maxX) - (w.x + w.width)) <= 2 && abs(Int(f.maxY) - (w.y + w.height)) <= 2
            XCTAssertTrue(ok, "\(page.file): expected \(w), got \(f)")
        }
    }
    #endif

    private func checkSamples(direction: ReadingDirection, name: String,
                              expected: (Manifest.Page) -> [Manifest.Rect]) throws {
        #if canImport(ImageIO)
        for page in try loadManifest().pages {
            if let issue = page.knownIssues[name] {
                // Fails today. Strict, so once the issue is fixed this fails as a reminder to drop the marker.
                XCTExpectFailure("\(page.file) \(name): known issue \(issue)") {
                    check(page, direction: direction, want: expected(page))
                }
            } else {
                check(page, direction: direction, want: expected(page))
            }
        }
        #else
        throw XCTSkip("Decoding sample PNGs needs ImageIO (macOS).")
        #endif
    }
}
