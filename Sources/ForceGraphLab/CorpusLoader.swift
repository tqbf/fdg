import Foundation
import ForceGraph

/// Loads `corpus/genres.json` (bundled as a resource of this target) into the
/// library's public model: `[GraphNode<CorpusMeta>]` + `[GraphEdge]`.
///
/// Decoding uses throwaway `Codable` shapes that mirror the corpus schema,
/// then maps into the public API. `weight`/`kind` survive on edges via weight;
/// `kind`/`family`/`facet`/`popularity` ride on the generic `Value`.
enum CorpusLoader {
    struct LoadedCorpus: Sendable {
        let nodes: [GraphNode<CorpusMeta>]
        let edges: [GraphEdge]
        let stats: Stats
    }

    struct Stats: Sendable {
        let nodes: Int
        let edges: Int
        let genres: Int
        let tags: Int
        let maxDegree: Int
        let maxDegreeNode: String
        let avgDegree: Double
    }

    enum LoadError: Error, CustomStringConvertible {
        case resourceMissing
        case decode(String)

        var description: String {
            switch self {
            case .resourceMissing:
                return "genres.json not found in the app bundle."
            case .decode(let message):
                return "Could not decode genres.json: \(message)"
            }
        }
    }

    /// Resolve the bundled corpus URL. Falls back to a repo-relative path so
    /// `swift run ForceGraphLab` works from the package root too.
    static func bundledURL() -> URL? {
        if let url = Bundle.module.url(forResource: "genres", withExtension: "json") {
            return url
        }
        let candidates = [
            URL(fileURLWithPath: "corpus/genres.json"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appending(path: "corpus/genres.json")
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    static func load(from url: URL) throws -> LoadedCorpus {
        let data = try Data(contentsOf: url)
        return try decode(data)
    }

    static func loadBundled() throws -> LoadedCorpus {
        guard let url = bundledURL() else { throw LoadError.resourceMissing }
        return try load(from: url)
    }

    static func decode(_ data: Data) throws -> LoadedCorpus {
        let raw: RawCorpus
        do {
            raw = try JSONDecoder().decode(RawCorpus.self, from: data)
        } catch {
            throw LoadError.decode(String(describing: error))
        }

        let nodes = raw.nodes.map { node -> GraphNode<CorpusMeta> in
            let kind: CorpusMeta.Kind = node.kind == "tag" ? .tag : .genre
            let meta = CorpusMeta(
                kind: kind,
                family: node.data.family,
                facet: node.data.facet,
                popularity: node.data.popularity ?? 0
            )
            return GraphNode(id: node.id, label: node.label, value: meta)
        }

        let edges = raw.edges.map {
            GraphEdge(a: $0.a, b: $0.b, weight: $0.weight)
        }

        let stats = Stats(
            nodes: raw.stats.nodes,
            edges: raw.stats.edges,
            genres: raw.stats.genres,
            tags: raw.stats.tags,
            maxDegree: raw.stats.maxDegree,
            maxDegreeNode: raw.stats.maxDegreeNode,
            avgDegree: raw.stats.avgDegree
        )

        return LoadedCorpus(nodes: nodes, edges: edges, stats: stats)
    }

    /// Subset to the first `nodeCap` nodes (and the induced edges) for quick
    /// iteration / small deterministic graphs. `nil` = full corpus.
    static func subset(_ corpus: LoadedCorpus, nodeCap: Int?) -> LoadedCorpus {
        guard let cap = nodeCap, cap < corpus.nodes.count else { return corpus }
        let kept = Array(corpus.nodes.prefix(cap))
        let ids = Set(kept.map(\.id))
        let edges = corpus.edges.filter { ids.contains($0.a) && ids.contains($0.b) }
        return LoadedCorpus(nodes: kept, edges: edges, stats: corpus.stats)
    }
}

// MARK: - Codable mirrors of the corpus schema

private struct RawCorpus: Decodable {
    let stats: RawStats
    let nodes: [RawNode]
    let edges: [RawEdge]
}

private struct RawStats: Decodable {
    let nodes: Int
    let edges: Int
    let genres: Int
    let tags: Int
    let maxDegree: Int
    let maxDegreeNode: String
    let avgDegree: Double
}

private struct RawNode: Decodable {
    let id: String
    let label: String
    let kind: String
    let data: RawNodeData
}

private struct RawNodeData: Decodable {
    let family: String?
    let facet: String?
    let popularity: Double?
}

private struct RawEdge: Decodable {
    let a: String
    let b: String
    let weight: Double
    let kind: String
}
