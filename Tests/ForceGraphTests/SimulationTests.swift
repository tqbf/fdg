import XCTest
@testable import ForceGraph

/// Phase 2 force-engine tests: convergence (energy decreases, alpha cools to
/// rest), Barnes–Hut accuracy vs. brute force, and a wall-clock perf
/// regression guard over the full corpus.
final class SimulationTests: XCTestCase {

    // MARK: - Helpers

    /// A small connected ring graph (deterministic, no payload).
    private func ringGraph(_ n: Int) -> Graph<Void> {
        let nodes = (0..<n).map { GraphNode<Void>(id: "n\($0)", label: "n\($0)") }
        var edges: [GraphEdge] = []
        for i in 0..<n {
            edges.append(GraphEdge(a: "n\(i)", b: "n\((i + 1) % n)", weight: 0.8))
        }
        return Graph(nodes: nodes, edges: edges)
    }

    /// Total displacement of one step: Σ‖p_after − p_before‖². This is the
    /// correct convergence proxy for an alpha-cooled integrator — `alpha`
    /// scales *displacement*, so a settling layout's per-step motion (its
    /// "energy") trends to zero even though instantaneous velocity is a
    /// damped transient that forces keep re-exciting.
    private func stepDisplacementEnergy(_ sim: inout Simulation) -> Double {
        let before = sim.positions
        sim.step()
        let after = sim.positions
        var e = 0.0
        for i in before.indices { e += (after[i] - before[i]).lengthSquared }
        return e
    }

    // MARK: - Convergence

    func testAlphaConvergesToRest() {
        let graph = ringGraph(60)
        let seed = SeededLayout.positions(for: graph, seed: 1)
        var sim = Simulation(graph: graph, seedPositions: seed)
        sim.reheat()

        XCTAssertEqual(sim.alpha, 1, accuracy: 1e-9, "reheat sets full heat")
        XCTAssertFalse(sim.isSettled)

        var steps = 0
        while !sim.isSettled && steps < 5_000 {
            sim.step()
            steps += 1
        }
        XCTAssertTrue(sim.isSettled, "layout must settle in bounded steps")
        XCTAssertLessThan(steps, 1_500, "settles in well under 1,500 steps (got \(steps))")
        XCTAssertLessThan(sim.alpha, sim.parameters.alphaMin, "alpha cooled below alphaMin")
    }

    func testSettledSimulationIdles() {
        let graph = ringGraph(40)
        var sim = Simulation(graph: graph, seedPositions: SeededLayout.positions(for: graph, seed: 0))
        sim.reheat()
        while !sim.isSettled { sim.step() }

        // Once settled, step() must be a no-op (idle ⇒ no CPU / no movement).
        let before = sim.positions
        let didStep = sim.step()
        XCTAssertFalse(didStep, "a settled sim does no work")
        XCTAssertEqual(sim.positions, before, "settled positions are frozen")
    }

    func testEnergyTrendsDownAsItSettles() {
        let graph = ringGraph(80)
        var sim = Simulation(graph: graph, seedPositions: SeededLayout.positions(for: graph, seed: 3))
        sim.reheat()

        // Let the layout get moving, sample per-step displacement early, run
        // it most of the way to settled, sample again: a cooling system's
        // per-step motion must collapse toward zero.
        for _ in 0..<20 { sim.step() }
        let early = stepDisplacementEnergy(&sim)
        for _ in 0..<400 { sim.step() }
        let late = stepDisplacementEnergy(&sim)

        XCTAssertLessThan(late, early, "per-step displacement decreases as alpha cools")
        XCTAssertLessThan(late, early * 0.05, "and it collapses substantially")
    }

    func testReheatRestartsMotion() {
        let graph = ringGraph(50)
        var sim = Simulation(graph: graph, seedPositions: SeededLayout.positions(for: graph, seed: 2))
        sim.reheat()
        while !sim.isSettled { sim.step() }
        XCTAssertTrue(sim.isSettled)

        sim.reheat()
        XCTAssertFalse(sim.isSettled, "reheat un-settles")
        XCTAssertEqual(sim.alpha, 1, accuracy: 1e-9)
    }

    func testPinnedNodeStaysFixed() {
        let graph = ringGraph(40)
        var sim = Simulation(graph: graph, seedPositions: SeededLayout.positions(for: graph, seed: 5))
        let target = Vector2(123, -45)
        sim.pin(index: 7, at: target, neighbors: [6, 8])

        for _ in 0..<300 { sim.step() }

        XCTAssertEqual(sim.positions[7].x, target.x, accuracy: 1e-9, "pinned x held")
        XCTAssertEqual(sim.positions[7].y, target.y, accuracy: 1e-9, "pinned y held")
    }

    // MARK: - Barnes–Hut accuracy

    /// Direct O(n²) repulsion, the ground truth the quadtree approximates.
    private func bruteForceRepulsion(
        positions: [Vector2],
        masses: [Double],
        k: Double,
        minDist: Double
    ) -> [Vector2] {
        let n = positions.count
        var forces = [Vector2](repeating: .zero, count: n)
        let minDistSq = minDist * minDist
        for i in 0..<n {
            var f = Vector2.zero
            for j in 0..<n where j != i {
                let d = positions[j] - positions[i]
                var distSq = d.lengthSquared
                if distSq < 1e-18 { continue }
                if distSq < minDistSq { distSq = minDistSq }
                let invDist = 1.0 / distSq.squareRoot()
                let mag = -k * masses[j] / distSq
                f += d * (mag * invDist)
            }
            forces[i] = f
        }
        return forces
    }

    func testBarnesHutApproximatesBruteForceAtSmallTheta() {
        // Deterministic pseudo-random cloud.
        var state: UInt64 = 0x9E3779B97F4A7C15
        func rng() -> Double {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return Double(state % 10_000) / 10_000.0
        }
        let n = 200
        let positions = (0..<n).map { _ in Vector2(rng() * 800 - 400, rng() * 800 - 400) }
        let masses = (0..<n).map { _ in 1.0 + rng() * 4 }

        let k = 1_400.0
        let minDist = 1.0

        var tree = Quadtree(capacity: n)
        tree.rebuild(positions: positions, masses: masses)

        let brute = bruteForceRepulsion(positions: positions, masses: masses, k: k, minDist: minDist)

        // Small theta ⇒ the tree barely approximates; force should be close.
        var stack: [Int] = []
        var maxRelError = 0.0
        var checked = 0
        for i in 0..<n {
            var f = Vector2.zero
            tree.repulsion(
                on: i, at: positions[i],
                repulsion: k, theta: 0.2, minDist: minDist,
                into: &f, stack: &stack
            )
            let ref = brute[i]
            let refMag = ref.length
            guard refMag > 1e-6 else { continue }
            let err = (f - ref).length / refMag
            maxRelError = max(maxRelError, err)
            checked += 1
        }
        XCTAssertGreaterThan(checked, n / 2, "most nodes had a measurable force")
        XCTAssertLessThan(
            maxRelError, 0.05,
            "Barnes–Hut at θ=0.2 within 5% of brute force (got \(maxRelError))"
        )
    }

    func testBarnesHutAggregateForceIsApproximatelyCorrectAtDefaultTheta() {
        // At the production θ≈0.9 the per-node error is larger, but the field
        // direction must still be sane: net force points away from the cloud
        // centroid for an outer node.
        let positions: [Vector2] = (0..<120).map {
            let a = Double($0) * 0.5
            return Vector2(cos(a) * Double($0), sin(a) * Double($0))
        }
        let masses = [Double](repeating: 1, count: positions.count)
        var tree = Quadtree(capacity: positions.count)
        tree.rebuild(positions: positions, masses: masses)

        let outer = positions.count - 1
        var f = Vector2.zero
        var stack: [Int] = []
        tree.repulsion(
            on: outer, at: positions[outer],
            repulsion: 1_000, theta: 0.9, minDist: 1,
            into: &f, stack: &stack
        )
        // Outward = same general direction as (outerPos - origin).
        let outward = positions[outer].normalized
        let dot = f.normalized.x * outward.x + f.normalized.y * outward.y
        XCTAssertGreaterThan(dot, 0.3, "repulsion pushes the outer node outward")
    }

    // MARK: - Perf regression (full corpus)

    func testFullCorpusStepThroughputUnderWallClockBound() throws {
        let graph = try FullCorpus.load()
        XCTAssertGreaterThan(graph.nodeCount, 1_500, "this is the real corpus")

        let seed = SeededLayout.positions(for: graph, seed: 0)
        var sim = Simulation(graph: graph, seedPositions: seed)
        sim.reheat()

        // Warm up (first step allocates the quadtree buffers).
        sim.step()

        let stepCount = 120
        let start = DispatchTime.now()
        for _ in 0..<stepCount { sim.step() }
        let seconds = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1e9
        let msPerStep = seconds / Double(stepCount) * 1_000

        // Regression guard. Release ms/step is ~1–3 ms (far under this); the
        // bound is generous for the slow debug-config test runner but still
        // asserts O(n log n) didn't regress to O(n²) — a 1,594-node naive step
        // is hundreds of ms+. Component-packed layout spreads positions over a
        // larger extent (deeper Barnes–Hut in debug), so the debug-runner
        // bound is 50 ms; a quadratic regression would blow far past it.
        XCTAssertLessThan(
            msPerStep, 50.0,
            "full-corpus step regressed: \(String(format: "%.2f", msPerStep)) ms/step"
        )
        // Surface the number in the test log for the PROGRESS record.
        print("[perf] full corpus: \(String(format: "%.2f", msPerStep)) ms/step over \(stepCount) steps")
    }

    func testFullCorpusSettlesWithoutDivergence() throws {
        let graph = try FullCorpus.load()
        var sim = Simulation(graph: graph, seedPositions: SeededLayout.positions(for: graph, seed: 0))
        sim.reheat()

        var steps = 0
        while !sim.isSettled && steps < 4_000 {
            sim.step()
            steps += 1
        }
        XCTAssertTrue(sim.isSettled, "full corpus settles")
        // No NaN / Inf escaped the integrator (divergence guard).
        for p in sim.positions {
            XCTAssertTrue(p.x.isFinite && p.y.isFinite, "positions stay finite")
        }
    }
}
