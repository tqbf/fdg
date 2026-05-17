import XCTest
import CoreGraphics
@testable import ForceGraph

/// Phase 4 edge-crossing tests: geometric correctness of the uniform-grid
/// detector, that it ignores shared endpoints / parallels, that it behaves on
/// the **sparse, disconnected** corpus (far fewer edges & crossings now), and a
/// perf guard proving it is *not* the O(E²) all-pairs test.
final class CrossingIndexTests: XCTestCase {

    /// A viewport that maps model 1:1 to screen at scale 1, big view.
    private func unitViewport(_ size: CGSize = CGSize(width: 1200, height: 900)) -> Viewport {
        var vp = Viewport()
        vp.scale = 1
        vp.viewSize = size
        vp.center(on: Vector2(size.width / 2, size.height / 2))
        return vp
    }

    private func edge(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> RenderSnapshot.Edge {
        RenderSnapshot.Edge(a: Vector2(ax, ay), b: Vector2(bx, by), weight: 1)
    }

    // MARK: - Geometry

    func testDetectsASingleCrossing() {
        // An X centred at (600,450): the two diagonals must cross once.
        let edges = [
            edge(500, 350, 700, 550),
            edge(500, 550, 700, 350)
        ]
        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: unitViewport(), viewSize: CGSize(width: 1200, height: 900))

        XCTAssertEqual(index.count, 1, "one X ⇒ exactly one crossing")
        let p = index.crossings[0].point
        XCTAssertEqual(p.x, 600, accuracy: 0.5)
        XCTAssertEqual(p.y, 450, accuracy: 0.5)
    }

    func testParallelEdgesDoNotCross() {
        let edges = [
            edge(100, 100, 400, 100),
            edge(100, 160, 400, 160)
        ]
        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: unitViewport(), viewSize: CGSize(width: 1200, height: 900))
        XCTAssertEqual(index.count, 0, "parallel segments never cross")
    }

    func testSharedEndpointIsNotACrossing() {
        // Two edges meeting at a common node (a real graph vertex) is not a
        // tangle and must not produce a knot.
        let edges = [
            edge(300, 300, 500, 500),
            edge(300, 300, 500, 100)
        ]
        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: unitViewport(), viewSize: CGSize(width: 1200, height: 900))
        XCTAssertEqual(index.count, 0, "edges sharing a vertex are not a crossing")
    }

    func testDisjointDistantEdgesDoNotCross() {
        let edges = [
            edge(100, 100, 200, 200),
            edge(900, 700, 1000, 800)
        ]
        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: unitViewport(), viewSize: CGSize(width: 1200, height: 900))
        XCTAssertEqual(index.count, 0, "far-apart edges share no grid cell, no crossing")
    }

    func testOffScreenEdgesAreExcluded() {
        // Both edges would cross, but far off screen — the visible-set reject
        // drops them so there's nothing to mark on screen.
        let edges = [
            edge(50_000, 50_000, 50_200, 50_200),
            edge(50_000, 50_200, 50_200, 50_000)
        ]
        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: unitViewport(), viewSize: CGSize(width: 1200, height: 900))
        XCTAssertEqual(index.count, 0, "off-screen crossings are not detected (clipped slice)")
    }

    func testGridDeduplicatesPairsSpanningManyCells() {
        // Two long edges crossing once but straddling many grid cells: the
        // pair must be reported exactly once, not once per shared cell.
        let edges = [
            edge(50, 50, 1150, 850),
            edge(50, 850, 1150, 50)
        ]
        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: unitViewport(), viewSize: CGSize(width: 1200, height: 900))
        XCTAssertEqual(index.count, 1, "a single crossing is reported once even across many cells")
    }

    func testIntersectionPrimitiveMatchesAnalyticPoint() {
        let s1 = CrossingIndex.Segment(a: CGPoint(x: 0, y: 0), b: CGPoint(x: 10, y: 10))
        let s2 = CrossingIndex.Segment(a: CGPoint(x: 0, y: 10), b: CGPoint(x: 10, y: 0))
        let p = try? XCTUnwrap(CrossingIndex.intersection(s1, s2))
        XCTAssertEqual(p?.x ?? -1, 5, accuracy: 1e-9)
        XCTAssertEqual(p?.y ?? -1, 5, accuracy: 1e-9)

        // Non-crossing (one segment short of the other).
        let s3 = CrossingIndex.Segment(a: CGPoint(x: 0, y: 10), b: CGPoint(x: 3, y: 7))
        XCTAssertNil(CrossingIndex.intersection(s1, s3), "stops short ⇒ no crossing")
    }

    func testClearEmptiesTheIndex() {
        let edges = [edge(500, 350, 700, 550), edge(500, 550, 700, 350)]
        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: unitViewport(), viewSize: CGSize(width: 1200, height: 900))
        XCTAssertEqual(index.count, 1)
        index.clear()
        XCTAssertEqual(index.count, 0, "clear drops every crossing")
        XCTAssertTrue(index.crossings.isEmpty)
    }

    // MARK: - Sparse / disconnected corpus

    func testHandlesSparseDisconnectedCorpus() throws {
        // The corpus is intentionally sparse & fragmented (~1,642 edges, ~268
        // isolated nodes, ~303 components). The detector must run cleanly over
        // a real settled layout and report a finite, sane crossing count for
        // the on-screen slice — not blow up on isolated nodes / components.
        let graph = try FullCorpus.load()
        var sim = Simulation(graph: graph, seedPositions: SeededLayout.positions(for: graph, seed: 0))
        sim.reheat()
        var steps = 0
        while !sim.isSettled && steps < 4_000 { sim.step(); steps += 1 }
        XCTAssertTrue(sim.isSettled, "corpus settles")

        // Resolve settled edge geometry, frame a readable slice on a populated
        // node, and detect crossings for what's on screen.
        let positions = sim.positions
        var edges: [RenderSnapshot.Edge] = []
        for e in graph.edges {
            guard let ia = graph.indexByID[e.a], let ib = graph.indexByID[e.b] else { continue }
            edges.append(RenderSnapshot.Edge(a: positions[ia], b: positions[ib], weight: e.weight))
        }

        var vp = Viewport()
        vp.scale = Viewport.readableScale
        vp.viewSize = CGSize(width: 1400, height: 1000)
        // Centre on a mid-degree node so the slice has structure.
        let centreIdx = graph.nodes.indices.first { graph.adjacency[$0].count >= 4 } ?? 0
        vp.center(on: positions[centreIdx])

        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: vp, viewSize: vp.viewSize)

        // The detector runs cleanly over a real settled, fragmented layout.
        // The true `count` is whatever the geometry says (the disconnected
        // components gravitate to one core, so it can be large) — the point of
        // Phase 4 is that the *drawn glyph set* stays legible while the count
        // stays honest.
        XCTAssertGreaterThan(index.count, 0, "a settled real layout has crossings")
        XCTAssertLessThanOrEqual(
            index.crossings.count, CrossingIndex.glyphBudget,
            "drawn knot glyphs are capped to the budget (legibility)"
        )
        XCTAssertLessThanOrEqual(
            index.crossings.count, index.count,
            "glyphs are a subset of the true crossing count"
        )
        for c in index.crossings {
            XCTAssertTrue(
                c.point.x.isFinite && c.point.y.isFinite,
                "every crossing point is finite"
            )
            // Direction vectors are unit length (used to draw the knot).
            let oLen = (c.overDirection.dx * c.overDirection.dx
                + c.overDirection.dy * c.overDirection.dy).squareRoot()
            XCTAssertEqual(oLen, 1, accuracy: 1e-6, "over-strand direction is a unit vector")
        }
    }

    func testGlyphSetIsBoundedAndCountIsTrueOnDenseInput() {
        // A deliberately dense bundle: many edges through a small region ⇒ a
        // huge true crossing count, but the drawn glyph set must stay capped
        // and spatially thinned so the tangle is still legible.
        var edges: [RenderSnapshot.Edge] = []
        for i in 0..<260 {
            let t = Double(i)
            edges.append(edge(300 + t, 300, 900 - t, 700))   // fan one way
            edges.append(edge(300, 300 + t, 900, 700 - t))   // fan the other
        }
        var vp = Viewport()
        vp.scale = 1
        vp.viewSize = CGSize(width: 1200, height: 1000)

        var index = CrossingIndex()
        index.recompute(edges: edges, viewport: vp, viewSize: vp.viewSize)

        XCTAssertGreaterThan(index.count, CrossingIndex.glyphBudget,
            "this dense fan has far more true crossings than the glyph budget")
        XCTAssertLessThanOrEqual(index.crossings.count, CrossingIndex.glyphBudget,
            "drawn glyphs never exceed the budget")
        // Spatial thinning: no two drawn knots collapse onto the exact same
        // sub-pixel point (the coarse-cell occupancy prevents pile-ups).
        var pts = Set<String>()
        for c in index.crossings {
            pts.insert("\(Int(c.point.x / 22))_\(Int(c.point.y / 22))")
        }
        XCTAssertEqual(
            pts.count, index.crossings.count,
            "drawn knots are spread one-per-cell, not stacked"
        )
    }

    func testEmptyAndSingletonInputsAreSafe() {
        var index = CrossingIndex()
        index.recompute(edges: [], viewport: unitViewport(), viewSize: CGSize(width: 800, height: 600))
        XCTAssertEqual(index.count, 0, "no edges ⇒ no crossings, no crash")

        index.recompute(
            edges: [edge(100, 100, 200, 200)],
            viewport: unitViewport(),
            viewSize: CGSize(width: 800, height: 600)
        )
        XCTAssertEqual(index.count, 0, "a single edge cannot cross anything")
    }

    // MARK: - Perf (not O(E²))

    func testGridDetectionIsNearLinearNotQuadratic() {
        // A grid of mostly non-overlapping short edges. The all-pairs O(E²)
        // test on this many edges would be ~hundreds of thousands of segment
        // tests; the spatial grid keeps the candidate set tiny. We assert a
        // generous wall-clock bound that the grid clears with room to spare
        // but a quadratic implementation would blow through.
        var edges: [RenderSnapshot.Edge] = []
        var rng: UInt64 = 0x1234_5678
        func rand() -> Double {
            rng ^= rng << 13; rng ^= rng >> 7; rng ^= rng << 17
            return Double(rng % 10_000) / 10_000.0
        }
        for _ in 0..<3_000 {
            let x = rand() * 1100 + 50
            let y = rand() * 800 + 50
            edges.append(edge(x, y, x + rand() * 40 - 20, y + rand() * 40 - 20))
        }
        var vp = Viewport()
        vp.scale = 1
        vp.viewSize = CGSize(width: 1200, height: 900)

        var index = CrossingIndex()
        let start = DispatchTime.now()
        index.recompute(edges: edges, viewport: vp, viewSize: vp.viewSize)
        let ms = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1e6

        // 3,000 edges. O(E²) ≈ 4.5M pair tests + Set churn — well over this on
        // a debug runner; the grid stays comfortably under it.
        XCTAssertLessThan(ms, 120, "grid detection over 3,000 edges took \(String(format: "%.1f", ms)) ms")
        print("[perf] CrossingIndex 3,000 edges: \(String(format: "%.2f", ms)) ms")
    }
}
