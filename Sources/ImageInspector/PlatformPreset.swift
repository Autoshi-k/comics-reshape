import Foundation
import CoreGraphics

/// One file (or set of files) a preset produces on download.
///
/// Specs are data, not code paths (see AGENTS.md §5): the renderer in ImageProcessor.swift
/// treats every spec the same way, so supporting a new platform size means adding a spec here.
public struct ExportSpec: Codable, Hashable, Sendable {
    /// What goes into the export.
    public enum Content: String, Codable, Sendable {
        /// One tall image: opening panel (header), every detected panel in reading order, closing panel (footer).
        case strip
        /// One image per detected panel, without the opening and closing panels.
        case singlePanels
    }

    public let content: Content
    /// Canvas width in pixels.
    public let width: Int
    /// Canvas height in pixels. `nil` means the height follows the content (a vertical scroll strip).
    public let height: Int?
    /// Empty margin, in canvas pixels, kept between the artwork and every canvas edge.
    public let padding: Int
    /// Fill used for padding and letterbox bars.
    public let background: RGBColor
    /// File name stem. A strip is saved as "<stem>.png"; single panels as "<stem>1.png", "<stem>2.png", …
    public let fileStem: String

    public struct RGBColor: Codable, Hashable, Sendable {
        public let red: Double, green: Double, blue: Double
        public static let white = RGBColor(red: 1, green: 1, blue: 1)
        public var cgColor: CGColor { CGColor(red: red, green: green, blue: blue, alpha: 1) }
    }
}

/// A choice in the Platform picker: the set of exports one download produces.
public struct PlatformPreset: Codable, Hashable, Identifiable, Sendable {
    /// Stable identifier, used to remember the user's choice. Never rename an existing id.
    public let id: String
    /// Name shown in the picker.
    public let name: String
    public let exports: [ExportSpec]
}

public extension ExportSpec {
    /// WEBTOON CANVAS strip: 800 px wide, any height.
    static let webtoonStrip = ExportSpec(
        content: .strip, width: 800, height: nil, padding: 0, background: .white, fileStem: "webtoon")
    /// One 1:1 Instagram post per panel.
    static let instagramSquare = ExportSpec(
        content: .singlePanels, width: 1080, height: 1080, padding: 40, background: .white, fileStem: "")
    /// One 4:5 Instagram post per panel.
    static let instagramPortrait = ExportSpec(
        content: .singlePanels, width: 1080, height: 1350, padding: 40, background: .white, fileStem: "")
}

public extension PlatformPreset {
    static let webtoonAndInstagramSquare = PlatformPreset(
        id: "webtoon+instagram-square", name: "Webtoon | Instagram square",
        exports: [.webtoonStrip, .instagramSquare])

    /// Selected when nothing was chosen yet, or a remembered id no longer exists.
    static let `default` = webtoonAndInstagramSquare

    /// Picker options, in display order.
    static let all: [PlatformPreset] = [
        webtoonAndInstagramSquare,
        PlatformPreset(id: "webtoon+instagram-portrait", name: "Webtoon | Instagram portrait",
                       exports: [.webtoonStrip, .instagramPortrait]),
        PlatformPreset(id: "webtoon",            name: "Webtoon",            exports: [.webtoonStrip]),
        PlatformPreset(id: "instagram-square",   name: "Instagram square",   exports: [.instagramSquare]),
        PlatformPreset(id: "instagram-portrait", name: "Instagram portrait", exports: [.instagramPortrait]),
    ]

    static func preset(withID id: String) -> PlatformPreset {
        all.first { $0.id == id } ?? .default
    }
}
