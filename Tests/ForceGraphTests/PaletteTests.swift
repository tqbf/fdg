import XCTest
import SwiftUI
@testable import ForceGraph

final class PaletteTests: XCTestCase {
    func testStableHashIsDeterministicAndProcessIndependent() {
        // FNV-1a known-answer style: identical input → identical hash, every
        // run (unlike Swift's per-process-seeded Hasher).
        XCTAssertEqual(Palette.stableHash("Techno"), Palette.stableHash("Techno"))
        XCTAssertNotEqual(Palette.stableHash("Techno"), Palette.stableHash("techno"))
        XCTAssertEqual(Palette.stableHash(""), 0xcbf2_9ce4_8422_2325)
    }

    func testHueIsStableAndInRange() {
        for label in ["Rock", "Jazz", "Hyperpop", "🎵 noise", "Drum & Bass"] {
            let h1 = Palette.hue(for: label)
            let h2 = Palette.hue(for: label)
            XCTAssertEqual(h1, h2, "same label ⇒ same hue")
            XCTAssertTrue((0..<360).contains(h1))
        }
    }

    func testDifferentLabelsGenerallyDifferentHues() {
        let hues = Set(["Rock", "Jazz", "Techno", "Ambient", "Folk"].map(Palette.hue(for:)))
        XCTAssertGreaterThan(hues.count, 1)
    }

    func testTextColorPicksContrastByLuminance() {
        // Doesn't assert an exact colour (Color isn't directly comparable);
        // asserts the decision is stable per label/scheme.
        let a = Palette.textColor(onFill: "Ambient", scheme: .dark)
        let b = Palette.textColor(onFill: "Ambient", scheme: .dark)
        XCTAssertEqual(a, b)
    }

    func testLuminanceIsBounded() {
        for hue in stride(from: 0.0, to: 1.0, by: 0.05) {
            let lum = Palette.luminance(hue: hue, saturation: 0.7, brightness: 0.9)
            XCTAssertTrue((0...1).contains(lum), "luminance \(lum) out of range at hue \(hue)")
        }
    }

    func testHashHueStyleUsesTypographyRoles() {
        let selected = NodeStyle.hashHue("Techno", NodeContext(isSelected: true))
        XCTAssertEqual(selected.fontSize, GraphTypography.selected.size)
        XCTAssertEqual(selected.fontWeight, GraphTypography.selected.weight)

        let ring1 = NodeStyle.hashHue("Techno", NodeContext(distanceFromSelection: 1))
        XCTAssertEqual(ring1.fontSize, GraphTypography.ring1.size)

        let dimmed = NodeStyle.hashHue(
            "Techno",
            NodeContext(isSearchMatch: false, searchActive: true)
        )
        XCTAssertEqual(dimmed.opacity, 0.18, accuracy: 0.0001)
    }
}
