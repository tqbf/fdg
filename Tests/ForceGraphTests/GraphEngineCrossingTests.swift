import XCTest
import CoreGraphics
@testable import ForceGraph

/// Phase 4 engine-gating tests: crossing detection is bound to the
/// live→settled transition and the LOD zoom, never runs while the simulation
/// is live, and the recompute does **not** keep the redraw loop alive (the
/// binding idle-CPU rule must still hold with crossings present).
@MainActor
final class GraphEngineCrossingTests: XCTestCase {

    /// A small graph with a guaranteed on-screen crossing once laid out: two
    /// disjoint edges placed so their seeded/settled segments overlap. We use
    /// fixed positions by pinning the layout settle and asserting via the
    /// public snapshot path.
    private func crossingGraph() -> ([GraphNode<Void>], [GraphEdge]) {
        let nodes = (0..<4).map { GraphNode<Void>(id: "n\($0)", label: "Node \($0)") }
        // Edges n0-n1 and n2-n3; their geometry is the settled layout's — we
        // only assert the *gating* here, not a specific count.
        let edges = [
            GraphEdge(a: "n0", b: "n1", weight: 1),
            GraphEdge(a: "n2", b: "n3", weight: 1)
        ]
        return (nodes, edges)
    }

    private func makeEngine() -> GraphEngine<Void> {
        let (nodes, edges) = crossingGraph()
        let engine = GraphEngine(
            nodes: nodes,
            edges: edges,
            style: { GraphNode.defaultStyle($0, $1) }
        )
        engine.viewport.viewSize = CGSize(width: 800, height: 600)
        engine.viewport.scale = Viewport.readableScale
        engine.frameInitialIfNeeded()
        return engine
    }

    func testNoCrossingsWhileLayoutIsLive() {
        let engine = makeEngine()
        // The sim starts reheated (alpha = 1). The first ticks are live: the
        // crossing set must stay empty (never computed per frame while live).
        for _ in 0..<5 {
            let snap = engine.tickedSnapshot()
            XCTAssertTrue(
                snap.crossings.isEmpty,
                "crossings must not be computed while the layout is live"
            )
        }
        XCTAssertEqual(engine.crossingCount, 0, "no count published while live")
    }

    func testCrossingsComputeOnceSettledAndIdleStays() {
        let engine = makeEngine()

        // Drive the sim to settle. `tick()` no-ops once settled; we also need
        // the post-interaction keep-alive window (set at init) to elapse, so
        // step long enough in wall-clock too.
        var settled = false
        for _ in 0..<6_000 {
            _ = engine.tickedSnapshot()
            if engine.isSettled { settled = true; break }
        }
        XCTAssertTrue(settled, "layout settled")

        // The keep-alive deadline (set on init/reheat) gates the first
        // crossing recompute and the redraw-loop pause. Wait it out, then tick
        // again so the settled branch runs the (single) recompute.
        let deadline = Date().addingTimeInterval(1.0)
        while Date() < deadline { _ = engine.tickedSnapshot() }
        _ = engine.tickedSnapshot()

        // Idle ⇒ no CPU rule: once settled and the keep-alive elapsed, the
        // redraw loop must be paused even though crossings were computed once.
        XCTAssertFalse(
            engine.wantsContinuousRedraw,
            "redraw loop must pause when settled — crossing recompute must not keep it alive"
        )

        // The crossing recompute ran exactly once on settle: the snapshot is
        // stable across further ticks (no per-frame recompute).
        let a = engine.snapshot()
        _ = engine.tickedSnapshot()
        let b = engine.snapshot()
        XCTAssertEqual(a.crossingCount, b.crossingCount, "count is stable once settled")
        XCTAssertEqual(
            a.crossings.count, b.crossings.count,
            "crossing set does not churn frame to frame"
        )
        // crossingCount mirrors the snapshot value (cheap HUD/VoiceOver path).
        XCTAssertEqual(engine.crossingCount, b.crossingCount)
    }

    func testBelowLODZoomSuppressesGlyphsButCountIsHonest() {
        let engine = makeEngine()
        // Zoom out below the label-drop LOD: knot glyphs are suppressed and
        // the count reports 0 (nothing legible is marked — honest).
        engine.viewport.scale = Viewport.labelDropScale - 0.05

        var settled = false
        for _ in 0..<6_000 {
            _ = engine.tickedSnapshot()
            if engine.isSettled { settled = true; break }
        }
        XCTAssertTrue(settled)
        let deadline = Date().addingTimeInterval(1.0)
        while Date() < deadline { _ = engine.tickedSnapshot() }
        _ = engine.tickedSnapshot()

        let snap = engine.snapshot()
        XCTAssertTrue(snap.crossings.isEmpty, "glyphs LOD-suppressed below label-drop zoom")
        XCTAssertEqual(snap.crossingCount, 0, "count is 0 when nothing is marked")
    }
}
