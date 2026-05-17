import XCTest
@testable import ForceGraph

final class GraphModelTests: XCTestCase {
    private func node(_ id: String) -> GraphNode<Void> {
        GraphNode(id: id, label: id)
    }

    func testAdjacencyIsUndirectedAndDeduplicated() {
        let graph = Graph(
            nodes: [node("a"), node("b"), node("c")],
            edges: [
                GraphEdge(a: "a", b: "b", weight: 0.4),
                GraphEdge(a: "b", b: "a", weight: 0.9), // parallel/reverse → merged
                GraphEdge(a: "b", b: "c", weight: 0.5)
            ]
        )

        XCTAssertEqual(graph.nodeCount, 3)
        XCTAssertEqual(graph.edgeCount, 2, "a~b and b~a collapse to one edge")
        XCTAssertEqual(Set(graph.adjacency[graph.index(of: "b")!]), ["a", "c"])
        XCTAssertEqual(graph.degree(of: "b"), 2)
        XCTAssertEqual(graph.degree(of: "a"), 1)

        let merged = graph.edges.first { $0.id == "a~b" }
        XCTAssertEqual(merged?.weight, 0.9, "max weight kept on collision")
    }

    func testDropsSelfLoopsUnknownEndpointsAndDuplicateNodes() {
        let graph = Graph(
            nodes: [node("a"), node("a"), node("b")], // dup id
            edges: [
                GraphEdge(a: "a", b: "a"),     // self-loop
                GraphEdge(a: "a", b: "ghost"), // unknown endpoint
                GraphEdge(a: "a", b: "b")
            ]
        )
        XCTAssertEqual(graph.nodeCount, 2)
        XCTAssertEqual(graph.edgeCount, 1)
        XCTAssertEqual(graph.degree(of: "a"), 1)
    }

    func testBFSDistance() {
        // a - b - c - d ;  e isolated
        let graph = Graph(
            nodes: [node("a"), node("b"), node("c"), node("d"), node("e")],
            edges: [
                GraphEdge(a: "a", b: "b"),
                GraphEdge(a: "b", b: "c"),
                GraphEdge(a: "c", b: "d")
            ]
        )
        XCTAssertEqual(graph.distance(from: "a", to: "a"), 0)
        XCTAssertEqual(graph.distance(from: "a", to: "b"), 1)
        XCTAssertEqual(graph.distance(from: "a", to: "c"), 2)
        XCTAssertEqual(graph.distance(from: "a", to: "d"), 3)
        XCTAssertNil(graph.distance(from: "a", to: "e"), "e is unreachable")
        XCTAssertNil(graph.distance(from: "a", to: "missing"), "unknown id")

        let all = graph.distances(from: "a")
        XCTAssertEqual(all["d"], 3)
        XCTAssertNil(all["e"])
        XCTAssertEqual(all["a"], 0)
    }

    func testGenericValuePayloadIsPreservedAndOpaque() {
        struct Meta: Sendable, Equatable { let tag: String }
        let graph = Graph(
            nodes: [GraphNode(id: "x", label: "X", value: Meta(tag: "hi"))],
            edges: []
        )
        XCTAssertEqual(graph.node("x")?.value, Meta(tag: "hi"))
    }
}
