import PanelDetection

/// A white RGBA page that tests draw simple comic layouts on.
struct TestPage {
    let width: Int
    let height: Int
    var pixels: [UInt8]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        pixels = [UInt8](repeating: 255, count: width * height * 4)
    }

    mutating func fill(_ r: PanelRect, gray: UInt8) {
        for y in max(0, r.minY)..<min(height, r.maxY) {
            for x in max(0, r.minX)..<min(width, r.maxX) {
                let i = (y * width + x) * 4
                pixels[i] = gray; pixels[i + 1] = gray; pixels[i + 2] = gray; pixels[i + 3] = 255
            }
        }
    }

    /// Draws a black panel border of `thickness` whose outer edge is `r`, plus some content inside.
    mutating func panel(_ r: PanelRect, thickness: Int = 4, withContent: Bool = true) {
        fill(PanelRect(x: r.x, y: r.y, width: r.width, height: thickness), gray: 0)
        fill(PanelRect(x: r.x, y: r.maxY - thickness, width: r.width, height: thickness), gray: 0)
        fill(PanelRect(x: r.x, y: r.y, width: thickness, height: r.height), gray: 0)
        fill(PanelRect(x: r.maxX - thickness, y: r.y, width: thickness, height: r.height), gray: 0)
        guard withContent else { return }
        // A gray block and a small black-outlined white box (like a speech bubble) inside the panel.
        fill(PanelRect(x: r.x + r.width / 3, y: r.y + r.height / 3, width: r.width / 4, height: r.height / 4), gray: 100)
        let bubble = PanelRect(x: r.x + thickness + 6, y: r.y + thickness + 6, width: r.width / 4, height: r.height / 6)
        fill(bubble, gray: 0)
        fill(PanelRect(x: bubble.x + 2, y: bubble.y + 2, width: bubble.width - 4, height: bubble.height - 4), gray: 255)
    }

    func detect() -> [PanelRect] {
        PanelDetector.detectPanelBoxes(pixels: pixels, width: width, height: height, bytesPerRow: width * 4)
    }
}
