import SwiftUI
import ForceGraph
import UniformTypeIdentifiers

/// The Lab's single window: a full-bleed graph with a sparse title-bar toolbar
/// (refit · appearance · inspector) and a collapsible right inspector. No
/// sidebar — single-purpose utility (macos-design). Empty state on load
/// failure, with all secondary UI hidden until content exists.
struct LabContentView: View {
    @State private var model = LabModel()
    @State private var showingFileImporter = false

    var body: some View {
        content
            .toolbar { toolbarContent }
            .preferredColorScheme(model.appearance)
            .task {
                if case .loading = model.corpusState {
                    model.loadBundledCorpus()
                }
            }
            .fileImporter(
                isPresented: $showingFileImporter,
                allowedContentTypes: [.json]
            ) { result in
                if case .success(let url) = result {
                    let scoped = url.startAccessingSecurityScopedResource()
                    model.loadCorpus(from: url)
                    if scoped { url.stopAccessingSecurityScopedResource() }
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch model.corpusState {
        case .loading:
            ProgressView("Loading corpus…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            LabEmptyStateView(
                message: message,
                onPickFile: { showingFileImporter = true },
                onRetry: { model.loadBundledCorpus() }
            )
        case .loaded(let corpus):
            LabLoadedLayout(model: model, corpus: corpus)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if case .loaded = model.corpusState {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    model.controller.recenter()
                } label: {
                    Label("Recenter", systemImage: "scope")
                }
                .help("Jump to a fresh readable area (the graph never fully fits — by design)")

                Picker("Appearance", selection: $model.appearance) {
                    Label("Light", systemImage: "sun.max").tag(ColorScheme.light)
                    Label("Dark", systemImage: "moon").tag(ColorScheme.dark)
                }
                .pickerStyle(.segmented)
                .help("Light / dark appearance")

                Button {
                    model.showInspector.toggle()
                } label: {
                    Label("Inspector", systemImage: "sidebar.right")
                }
                .help("Toggle the inspector")
            }
        }
    }
}
