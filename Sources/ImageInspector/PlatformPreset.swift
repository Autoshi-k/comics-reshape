import Foundation
import CoreGraphics

/// A platform target the output is exported to: canvas size, padding and background.
///
/// Presets are data, not code paths (see AGENTS.md §5). To add a platform, add an entry to
/// `PlatformPreset.all`; the renderer in ImageProcessor.swift handles every preset the same way.
public struct PlatformPreset: Codable, Hashable, Identifiable, Sendable {
    /// Stable identifier, used to remember the user's choice. Never rename an existing id.
    public let id: String
    /// Name shown in the UI.
    public let name: String
    /// Canvas width in pixels. `nil` keeps the processed image's natural size (no resizing at all).
    public let width: Int?
    /// Canvas height in pixels. `nil` means the height follows the content (e.g. a vertical scroll strip).
    public let height: Int?
    /// Empty margin, in canvas pixels, kept between the artwork and every canvas edge.
    public let padding: Int
    /// Fill used for padding and letterbox bars.
    public let background: RGBColor

    public struct RGBColor: Codable, Hashable, Sendable {
        public let red: Double, green: Double, blue: Double
        public static let white = RGBColor(red: 1, green: 1, blue: 1)
        public static let black = RGBColor(red: 0, green: 0, blue: 0)
        public var cgColor: CGColor { CGColor(red: red, green: green, blue: blue, alpha: 1) }
    }

    /// True for the preset that leaves the output untouched.
    public var isPassthrough: Bool { width == nil && height == nil && padding == 0 }

    /// Short size label for the UI, e.g. "1080 × 1350" or "800 wide".
    public var sizeLabel: String {
        switch (width, height) {
        case let (w?, h?): return "\(w) × \(h)"
        case let (w?, nil): return "\(w) wide"
        case let (nil, h?): return "\(h) tall"
        case (nil, nil):    return "natural size"
        }
    }
}

public extension PlatformPreset {
    static let original = PlatformPreset(
        id: "original", name: "Original", width: nil, height: nil, padding: 0, background: .white)

    /// Built-in presets, in the order shown in the picker.
    static let all: [PlatformPreset] = [
        original,
        PlatformPreset(id: "instagram-square",   name: "Instagram square",   width: 1080, height: 1080, padding: 40, background: .white),
        PlatformPreset(id: "instagram-portrait", name: "Instagram portrait", width: 1080, height: 1350, padding: 40, background: .white),
        PlatformPreset(id: "stories",            name: "Stories / Reels",    width: 1080, height: 1920, padding: 60, background: .white),
        PlatformPreset(id: "webtoon-strip",      name: "Webtoon strip",      width: 800,  height: nil,  padding: 0,  background: .white),
        PlatformPreset(id: "wide-banner",        name: "Wide banner",        width: 1500, height: 500,  padding: 20, background: .white),
    ]

    static func preset(withID id: String) -> PlatformPreset {
        all.first { $0.id == id } ?? original
    }
}
