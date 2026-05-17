import SwiftUI

/// The loaded state: full-bleed graph plus the collapsible right inspector.
/// Extracted from `LabContentView` so the content view stays a short
/// state-switch (swiftui-pro: prefer extracted `View` structs over
/// `@ViewBuilder` props).
struct LabLoadedLayout: View {
    @Bindable var model: LabModel
    let corpus: CorpusLoader.LoadedCorpus

    var body: some View {
        HStack(spacing: 0) {
            LabGraphView(model: model, corpus: model.activeCorpus ?? corpus)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if model.showInspector {
                Divider()
                LabInspectorView(model: model, stats: corpus.stats)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.showInspector)
    }
}
