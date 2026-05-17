import SwiftUI
import ForceGraph

/// Lab-app state: the loaded corpus, the live inspector knobs, and the current
/// selection. The single `@Observable` the Lab views share.
@Observable
@MainActor
final class LabModel {
    enum CorpusState {
        case loading
        case loaded(CorpusLoader.LoadedCorpus)
        case failed(String)
    }

    var corpusState: CorpusState = .loading
    var selection: NodeID?

    // Inspector knobs (Phase 1: scope, appearance, label LOD).
    var nodeCap: Int? = nil
    /// Light is the primary mode — most host interfaces are light.
    var appearance: ColorScheme = .light
    var showInspector = false

    /// The imperative handle into the live `ForceGraphView` simulation:
    /// Phase 2 force knobs + reseed/recenter + alpha/settle read-outs.
    /// Replaces the Phase 1 `.id()`-remake tokens.
    var controller = GraphController()

    func loadBundledCorpus() {
        corpusState = .loading
        do {
            let corpus = try CorpusLoader.loadBundled()
            corpusState = .loaded(corpus)
        } catch {
            corpusState = .failed(String(describing: error))
        }
    }

    func loadCorpus(from url: URL) {
        corpusState = .loading
        do {
            let corpus = try CorpusLoader.load(from: url)
            corpusState = .loaded(corpus)
        } catch {
            corpusState = .failed(String(describing: error))
        }
    }

    var activeCorpus: CorpusLoader.LoadedCorpus? {
        guard case .loaded(let corpus) = corpusState else { return nil }
        return CorpusLoader.subset(corpus, nodeCap: nodeCap)
    }
}
