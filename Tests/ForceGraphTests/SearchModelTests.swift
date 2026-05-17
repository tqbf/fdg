import XCTest
import SwiftUI
@testable import ForceGraph

/// Phase 3 search tests: matching + ranking correctness, narrow-to-one
/// detection, incremental query edit/clear, cycling, and the
/// distance → type-role mapping the focal hierarchy depends on.
@MainActor
final class SearchModelTests: XCTestCase {

    // MARK: - Helpers

    private func model(_ labels: [String]) -> SearchModel {
        let m = SearchModel()
        m.setCorpus(
            ids: labels.map { "id:\($0)" },
            labels: labels
        )
        return m
    }

    private func type(_ m: SearchModel, _ text: String) {
        for character in text { m.append(character) }
    }

    // MARK: - Matching correctness

    func testCaseInsensitivePrefixMatch() {
        let m = model(["Techno", "Tech House", "Detroit Techno", "Jazz"])
        type(m, "TECH")
        let ids = Set(m.matches.map(\.id))
        XCTAssertTrue(ids.contains("id:Techno"))
        XCTAssertTrue(ids.contains("id:Tech House"))
        XCTAssertTrue(ids.contains("id:Detroit Techno")) // word-boundary
        XCTAssertFalse(ids.contains("id:Jazz"))
    }

    func testEmptyQueryMatchesNothingAndIsInactive() {
        let m = model(["Rock", "Jazz"])
        XCTAssertFalse(m.isActive)
        XCTAssertTrue(m.matches.isEmpty)
        type(m, "x")
        XCTAssertTrue(m.isActive)
        m.deleteBackward()
        XCTAssertFalse(m.isActive)
        XCTAssertTrue(m.matches.isEmpty)
    }

    func testNoMatchYieldsEmptyButStaysActive() {
        let m = model(["Rock", "Jazz", "Folk"])
        type(m, "zzzzz")
        XCTAssertTrue(m.isActive, "a query with no hits is still 'active' so the HUD can show 0")
        XCTAssertTrue(m.matches.isEmpty)
        XCTAssertNil(m.activeMatchID)
        XCTAssertNil(m.narrowedToOne)
    }

    func testSubsequenceFuzzyMatch() {
        // "drb" is not a prefix nor a word-prefix, but appears in order.
        let m = model(["Drum & Bass", "Dubstep", "Ambient"])
        type(m, "drb")
        let ids = Set(m.matches.map(\.id))
        XCTAssertTrue(ids.contains("id:Drum & Bass"), "d…r…b is an in-order subsequence")
        XCTAssertFalse(ids.contains("id:Ambient"))
    }

    func testWordBoundaryPrefixMatches() {
        let m = model(["Deep House", "Progressive House", "Housey"])
        type(m, "house")
        let house = m.matches.first { $0.id == "id:Deep House" }
        XCTAssertEqual(house?.kind, .wordPrefix, "‘house’ prefixes the 2nd word of ‘Deep House’")
        let housey = m.matches.first { $0.id == "id:Housey" }
        XCTAssertEqual(housey?.kind, .exactPrefix, "‘house’ is an exact prefix of ‘Housey’")
    }

    // MARK: - Ranking

    func testRankingExactPrefixBeatsWordBeatsFuzzy() {
        // "tech": exact-prefix=Techno; word-prefix=Deep Tech; fuzzy=Trench.
        let m = model(["Trench", "Deep Tech", "Techno"])
        type(m, "tech")
        XCTAssertEqual(m.matches.first?.id, "id:Techno", "exact prefix ranks first")
        let kinds = m.matches.map(\.kind)
        XCTAssertEqual(kinds, kinds.sorted(), "matches are sorted best-kind first")
        XCTAssertEqual(m.matches.first?.kind, .exactPrefix)
        XCTAssertEqual(m.matches.last?.kind, .subsequence)
    }

    func testRankingTieBreaksByShorterLabel() {
        let m = model(["Techno Bunker Berlin", "Techno", "Technical Death Metal"])
        type(m, "tech")
        // All three are exact-prefix matches at position 0; the shortest
        // label ("Techno") should sort first.
        XCTAssertEqual(m.matches.first?.id, "id:Techno")
    }

    // MARK: - Narrow-to-one

    func testNarrowToOneDetection() {
        let m = model(["Ambient", "Ambient Dub", "Techno"])
        type(m, "amb")
        XCTAssertNil(m.narrowedToOne, "two ‘amb’ matches → not narrowed")
        type(m, "ient ") // "ambient " now only prefixes "Ambient Dub"… plus "Ambient"? no trailing space
        // "ambient " is an exact prefix of "Ambient Dub" only.
        XCTAssertEqual(m.narrowedToOne, "id:Ambient Dub")
        XCTAssertEqual(m.matches.count, 1)
    }

    func testNarrowToOneClearsWhenAmbiguousAgain() {
        let m = model(["House", "Housey", "Jazz"])
        type(m, "housey")
        XCTAssertEqual(m.narrowedToOne, "id:Housey")
        m.deleteBackward() // "house" → matches House + Housey
        XCTAssertNil(m.narrowedToOne)
        XCTAssertEqual(m.matches.count, 2)
    }

    // MARK: - Query edit / clear

    func testIncrementalEditNarrowsThenWidens() {
        let m = model(["Rock", "Rockabilly", "Rococo", "Jazz"])
        type(m, "r")
        let afterR = Set(m.matches.map(\.id))
        XCTAssertTrue(afterR.isSuperset(of: ["id:Rock", "id:Rockabilly", "id:Rococo"]))
        type(m, "ock")
        XCTAssertEqual(Set(m.matches.map(\.id)), ["id:Rock", "id:Rockabilly"])
        m.deleteBackward() // back to "roc"
        m.deleteBackward() // "ro"
        XCTAssertTrue(Set(m.matches.map(\.id)).contains("id:Rococo"))
    }

    func testClearResetsEverything() {
        let m = model(["Rock", "Jazz"])
        type(m, "ro")
        XCTAssertFalse(m.matches.isEmpty)
        m.clear()
        XCTAssertEqual(m.query, "")
        XCTAssertTrue(m.matches.isEmpty)
        XCTAssertTrue(m.matchIDs.isEmpty)
        XCTAssertNil(m.activeMatchID)
        XCTAssertFalse(m.isActive)
    }

    func testSetQueryReplacesWholeQuery() {
        let m = model(["Techno", "Trance", "House"])
        m.setQuery("tr")
        XCTAssertEqual(m.query, "tr")
        XCTAssertEqual(Set(m.matches.map(\.id)), ["id:Trance"])
        m.setQuery("tr") // no-op when unchanged
        XCTAssertEqual(m.matches.count, 1)
    }

    func testCorpusChangeReevaluatesQuery() {
        let m = model(["Techno"])
        type(m, "zq") // not a subsequence of "techno"
        XCTAssertTrue(m.matches.isEmpty)
        m.setQuery("ho")
        XCTAssertEqual(Set(m.matches.map(\.id)), ["id:Techno"], "h…o is in ‘Techno’")
        m.setCorpus(ids: ["id:House", "id:Hop"], labels: ["House", "Hip Hop"])
        XCTAssertEqual(
            Set(m.matches.map(\.id)),
            ["id:House", "id:Hop"],
            "query re-evaluated against the new corpus"
        )
    }

    // MARK: - Cycling (↑/↓)

    func testCycleForwardAndBackwardWraps() {
        let m = model(["Acid", "Acid House", "Acid Jazz"])
        type(m, "acid")
        XCTAssertEqual(m.activeMatchIndex, 0, "active starts at the top match")
        let first = m.activeMatchID
        m.cycleForward()
        XCTAssertEqual(m.activeMatchIndex, 1)
        m.cycleForward()
        m.cycleForward()
        XCTAssertEqual(m.activeMatchIndex, 0, "wraps back to the top")
        XCTAssertEqual(m.activeMatchID, first)
        m.cycleBackward()
        XCTAssertEqual(m.activeMatchIndex, m.matches.count - 1, "backward from 0 wraps to the end")
    }

    func testCycleNoOpWhenNoMatches() {
        let m = model(["Rock"])
        type(m, "zzz")
        m.cycleForward()
        XCTAssertNil(m.activeMatchIndex)
        m.cycleBackward()
        XCTAssertNil(m.activeMatchIndex)
    }

    // MARK: - distance → type-role mapping (focal legibility)

    func testDistanceRoleMapping() {
        XCTAssertEqual(GraphTypography.role(forDistance: 0).size, GraphTypography.selected.size)
        XCTAssertEqual(GraphTypography.role(forDistance: 0).weight, .bold)
        XCTAssertEqual(GraphTypography.role(forDistance: 1).size, GraphTypography.ring1.size)
        XCTAssertEqual(GraphTypography.role(forDistance: 1).weight, .semibold)
        XCTAssertEqual(GraphTypography.role(forDistance: 2).size, GraphTypography.ring2.size)
        XCTAssertEqual(GraphTypography.role(forDistance: 5).size, GraphTypography.distant.size)
        XCTAssertEqual(GraphTypography.role(forDistance: nil).size, GraphTypography.base.size)
        // De-emphasis is opacity, never a thinner weight than the base.
        XCTAssertGreaterThanOrEqual(GraphTypography.distant.opacity, 0.6)
        XCTAssertLessThan(GraphTypography.distant.opacity, GraphTypography.ring2.opacity)
    }

    func testSearchNonMatchDimsToPointOneEight() {
        // The default resolver must dim non-matches to ~0.18 while search is
        // active, and keep matches full-strength + at least Semibold.
        let nonMatch = NodeContext(isSearchMatch: false, searchActive: true, degree: 3)
        let nonStyle = NodeStyle.hashHue("Reggae", nonMatch, scheme: .light)
        XCTAssertEqual(nonStyle.opacity, 0.18, accuracy: 1e-9)

        let match = NodeContext(isSearchMatch: true, searchActive: true, degree: 3)
        let matchStyle = NodeStyle.hashHue("Reggae", match, scheme: .light)
        XCTAssertEqual(matchStyle.opacity, 1.0, accuracy: 1e-9)
        XCTAssertTrue(
            matchStyle.fontWeight.isSemiboldOrBolder,
            "a search match reads at least Semibold"
        )
        // +1 size step over the base role it would otherwise have had.
        let baseStyle = NodeStyle.hashHue(
            "Reggae",
            NodeContext(degree: 3),
            scheme: .light
        )
        XCTAssertGreaterThan(matchStyle.fontSize, baseStyle.fontSize)
    }

    func testSearchMatchNeverOutShoutsTheFocalNode() {
        // A matched, selected node still caps at the focal size.
        let ctx = NodeContext(
            isSelected: true,
            isSearchMatch: true,
            searchActive: true,
            degree: 3
        )
        let style = NodeStyle.hashHue("Reggae", ctx, scheme: .light)
        XCTAssertLessThanOrEqual(style.fontSize, GraphTypography.selected.size)
    }

    // MARK: - Performance (instant per keystroke on the full corpus)

    func testMatchingIsFastOnFullCorpus() throws {
        let graph = try FullCorpus.load()
        let m = SearchModel()
        m.setCorpus(ids: graph.nodes.map(\.id), labels: graph.nodes.map(\.label))
        // Worst-ish case: a short common substring producing many hits.
        measure {
            for _ in 0..<20 {
                m.setQuery("")
                for character in "techno" { m.append(character) }
            }
        }
        XCTAssertFalse(m.matches.isEmpty)
    }
}

// Test-only helper to assert on Font.Weight without making it Comparable.
private extension Font.Weight {
    /// True if at least Semibold (the search-match requirement).
    var isSemiboldOrBolder: Bool {
        self == .semibold || self == .bold || self == .heavy || self == .black
    }
}
