import SwiftUI
import ForceGraph

/// Hosts the public `ForceGraphView` for the active corpus, wiring the Lab's
/// selection binding, the genre/tag style callback, and the `GraphController`
/// that drives the inspector knobs.
///
/// Phase 2 removes the Phase 1 `.id(graphIdentity)` workaround: changed
/// `nodes`/`edges` now propagate into the engine itself (see
/// `GraphEngine.update`), and reseed / recenter go through the controller,
/// so we no longer drop the running simulation by re-identifying the subtree.
/// The corpus *subset* still re-identifies (a different node set is a genuinely
/// different graph).
struct LabGraphView: View {
    @Bindable var model: LabModel
    let corpus: CorpusLoader.LoadedCorpus

    var body: some View {
        ForceGraphView(
            nodes: corpus.nodes,
            edges: corpus.edges,
            selection: $model.selection,
            style: { node, ctx in
                LabNodeStyle.resolve(node, ctx, scheme: model.appearance)
            },
            onActivate: { node in
                print("Activated:", node.id, "—", node.label)
            },
            controller: model.controller
        )
        .id(model.nodeCap.map(String.init) ?? "all")
    }
}
