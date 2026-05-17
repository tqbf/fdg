import XCTest
@testable import ForceGraph

/// Mirrors of the `corpus/genres.json` schema (the production decoder lives in
/// the `ForceGraphLab` executable target, which a test target can't import, so
/// the schema is re-declared here and the result fed through the public model).
private struct RawCorpus: Decodable {
    struct Stats: Decodable {
        let nodes: Int
        let edges: Int
        let genres: Int
        let tags: Int
        let maxDegree: Int
        let maxDegreeNode: String
        let avgDegree: Double
    }
    struct Node: Decodable {
        struct Data: Decodable {
            let family: String?
            let facet: String?
            let popularity: Double?
        }
        let id: String
        let label: String
        let kind: String
        let data: Data
    }
    struct Edge: Decodable {
        let a: String
        let b: String
        let weight: Double
        let kind: String
    }
    let stats: Stats
    let nodes: [Node]
    let edges: [Edge]
}

struct CorpusMetaFixture: Sendable, Hashable {
    let kind: String
    let family: String?
    let facet: String?
    let popularity: Double
}

final class CorpusDecodeTests: XCTestCase {
    private func corpusURL() throws -> URL {
        let url = Bundle.module.url(forResource: "genres", withExtension: "json")
        return try XCTUnwrap(url, "genres.json must be bundled with the test target")
    }

    /// Regeneration-robust: assert the corpus is internally consistent and has
    /// a realistically *sparse* shape, not brittle exact magic numbers.
    func testCorpusIsConsistentAndRealisticallySparse() throws {
        let data = try Data(contentsOf: try corpusURL())
        let raw = try JSONDecoder().decode(RawCorpus.self, from: data)

        // stats block agrees with the actual arrays.
        XCTAssertEqual(raw.stats.nodes, raw.nodes.count)
        XCTAssertEqual(raw.stats.edges, raw.edges.count)
        XCTAssertEqual(raw.stats.genres + raw.stats.tags, raw.nodes.count)

        // Big enough to be a real test, fixed node target.
        XCTAssertEqual(raw.nodes.count, 1594, "node target")

        // Real genre/tag data is very sparse: ~2 avg degree, not a mesh.
        XCTAssertTrue(
            (1.0...3.5).contains(raw.stats.avgDegree),
            "avg degree \(raw.stats.avgDegree) should be very sparse (1…3.5)"
        )
        XCTAssertLessThan(
            raw.edges.count, raw.nodes.count * 2,
            "edge/node ratio should stay very sparse"
        )

        // Degree distribution: most nodes have only 1–2 connections, and a
        // real chunk are isolated (no link at all). Encodes the explicit
        // requirement: "some genres connected to only 1-2 others; no guarantee
        // the graph is even connected."
        var degree: [String: Int] = [:]
        for e in raw.edges {
            degree[e.a, default: 0] += 1
            degree[e.b, default: 0] += 1
        }
        let lowDegreeShare = Double(degree.values.filter { $0 <= 2 }.count)
            / Double(raw.nodes.count)
        XCTAssertGreaterThan(
            lowDegreeShare, 0.5,
            "most nodes should have ≤2 connections, got \(lowDegreeShare)"
        )
        let isolated = raw.nodes.count - degree.count
        XCTAssertGreaterThan(
            isolated, 50,
            "the corpus must contain isolated nodes (not fully connected)"
        )

        // The graph is intentionally NOT fully connected: it fragments into
        // many components. Build adjacency and count components.
        var adjacency: [String: [String]] = [:]
        for e in raw.edges {
            adjacency[e.a, default: []].append(e.b)
            adjacency[e.b, default: []].append(e.a)
        }
        var seen = Set<String>()
        var componentCount = 0
        for node in raw.nodes where !seen.contains(node.id) {
            componentCount += 1
            var stack = [node.id]
            seen.insert(node.id)
            while let u = stack.popLast() {
                for v in adjacency[u] ?? [] where !seen.contains(v) {
                    seen.insert(v)
                    stack.append(v)
                }
            }
        }
        XCTAssertGreaterThan(
            componentCount, 20,
            "corpus must fragment into many components, got \(componentCount)"
        )
    }

    func testCorpusBuildsValidGraphThroughPublicModel() throws {
        let data = try Data(contentsOf: try corpusURL())
        let raw = try JSONDecoder().decode(RawCorpus.self, from: data)

        let nodes = raw.nodes.map { n -> GraphNode<CorpusMetaFixture> in
            GraphNode(
                id: n.id,
                label: n.label,
                value: CorpusMetaFixture(
                    kind: n.kind,
                    family: n.data.family,
                    facet: n.data.facet,
                    popularity: n.data.popularity ?? 0
                )
            )
        }
        let edges = raw.edges.map { GraphEdge(a: $0.a, b: $0.b, weight: $0.weight) }

        let graph = Graph(nodes: nodes, edges: edges)

        // Corpus is already de-duplicated, so the public model should keep
        // every node and edge.
        XCTAssertEqual(graph.nodeCount, raw.nodes.count)
        XCTAssertEqual(graph.edgeCount, raw.edges.count)

        // The hub the generator reported is present with the reported degree
        // (drives the public-model degree/adjacency path) — and it is a
        // genuine hub well above the sparse average.
        let hub = raw.stats.maxDegreeNode
        let hubID = try XCTUnwrap(
            raw.nodes.first { $0.label == hub }?.id,
            "max-degree node \(hub) present"
        )
        XCTAssertEqual(graph.degree(of: hubID), raw.stats.maxDegree, "reported hub degree")
        XCTAssertGreaterThan(Double(raw.stats.maxDegree), raw.stats.avgDegree * 3)

        // Weights survived in 0...1.
        for edge in graph.edges {
            XCTAssertTrue((0...1).contains(edge.weight), "weight \(edge.weight) out of 0...1")
        }

        // BFS works through the public model; the hub reaches a real
        // neighbourhood (sparse graphs aren't fully connected — don't assume).
        let reach = graph.distances(from: hubID)
        XCTAssertGreaterThan(reach.count, 50, "hub reaches a substantial neighbourhood")
    }
}
