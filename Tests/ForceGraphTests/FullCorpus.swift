import XCTest
@testable import ForceGraph

/// Loads the bundled `genres.json` into a `Graph` for the Phase 2 perf /
/// convergence tests. The production decoder lives in the `ForceGraphLab`
/// executable target (a test target can't import it), so the schema is
/// re-declared here — the same approach `CorpusDecodeTests` uses.
enum FullCorpus {
    private struct Raw: Decodable {
        struct Node: Decodable { let id: String; let label: String }
        struct Edge: Decodable { let a: String; let b: String; let weight: Double }
        let nodes: [Node]
        let edges: [Edge]
    }

    static func load() throws -> Graph<Void> {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "genres", withExtension: "json"),
            "genres.json must be bundled with the test target"
        )
        let raw = try JSONDecoder().decode(Raw.self, from: try Data(contentsOf: url))
        let nodes = raw.nodes.map { GraphNode<Void>(id: $0.id, label: $0.label) }
        let edges = raw.edges.map { GraphEdge(a: $0.a, b: $0.b, weight: $0.weight) }
        return Graph(nodes: nodes, edges: edges)
    }
}
