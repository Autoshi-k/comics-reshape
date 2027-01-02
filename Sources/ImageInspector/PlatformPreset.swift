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

/// A choice in the Export picker: the set of exports one download produces.
public struct PlatformPreset: Codable, Hashable, Identifiable, Sendable {
    /// Stable identifier, used to remember the user's choice. Never rename an existing id.
    public let id: String
    /// Name shown in the picker.
    public let name: String
    public let exports: [ExportSpec]
}

public extension ExportSpec {
    /// Vertical scroll strip: 800 px wide, any height (the width vertical-scroll comic sites expect).
    static let verticalStrip = ExportSpec(
        content: .strip, width: 800, height: nil, padding: 0, background: .white, fileStem: "strip")
    /// One 1:1 (1080×1080) social post per panel.
    static let squarePost = ExportSpec(
        content: .singlePanels, width: 1080, height: 1080, padding: 40, background: .white, fileStem: "")
    /// One 4:5 (1080×1350) social post per panel.
    static let portraitPost = ExportSpec(
        content: .singlePanels, width: 1080, height: 1350, padding: 40, background: .white, fileStem: "")
}

public extension PlatformPreset {
    // Ids predate the generic names (#19). They are internal, remembered in UserDefaults, and must not change.
    static let stripAndSquarePosts = PlatformPreset(
        id: "webtoon+instagram-square", name: "Vertical strip + square posts",
        exports: [.verticalStrip, .squarePost])

    /// Selected when nothing was chosen yet, or a remembered id no longer exists.
    static let `default` = stripAndSquarePosts

    /// Picker options, in display order.
    static let all: [PlatformPreset] = [
        stripAndSquarePosts,
        PlatformPreset(id: "webtoon+instagram-portrait", name: "Vertical strip + portrait posts",
                       exports: [.verticalStrip, .portraitPost]),
        PlatformPreset(id: "webtoon",            name: "Vertical strip",       exports: [.verticalStrip]),
        PlatformPreset(id: "instagram-square",   name: "Square posts (1:1)",   exports: [.squarePost]),
        PlatformPreset(id: "instagram-portrait", name: "Portrait posts (4:5)", exports: [.portraitPost]),
    ]

    static func preset(withID id: String) -> PlatformPreset {
        all.first { $0.id == id } ?? .default
    }
}
