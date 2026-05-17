import SwiftUI
import ForceGraph

/// The collapsible right inspector: live knobs so we can tweak and perfect the
/// control. Phase 2 adds the force tunables (in the extracted
/// `LabForcesSection`), reseed / recenter, and an alpha + settle read-out, all
/// driven through the shared `GraphController`.
struct LabInspectorView: View {
    @Bindable var model: LabModel
    let stats: CorpusLoader.Stats

    private static let caps: [Int?] = [nil, 100, 400, 800]

    var body: some View {
        Form {
            Section("Simulation") {
                LabeledContent("Alpha") {
                    Text(model.controller.alpha, format: .number.precision(.fractionLength(4)))
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                LabeledContent("State") {
                    Label(
                        model.controller.isSettled ? "Settled" : "Running",
                        systemImage: model.controller.isSettled ? "pause.circle" : "waveform.path"
                    )
                    .foregroundStyle(model.controller.isSettled ? .secondary : Color.accentColor)
                    .labelStyle(.titleAndIcon)
                }
                LabeledContent("Crossings") {
                    Label("\(model.controller.crossingCount)", systemImage: "scribble.variable")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .labelStyle(.titleAndIcon)
                        .help("On-screen edge crossings (detected on settle; knot glyphs are a thinned subset)")
                }
                HStack {
                    Button("Reseed", systemImage: "dice", action: model.controller.reseed)
                    Button("Recenter", systemImage: "scope", action: model.controller.recenter)
                }
                .buttonStyle(.bordered)
            }

            LabForcesSection(controller: model.controller)

            Section("Corpus") {
                LabeledContent("Nodes", value: "\(stats.nodes)")
                LabeledContent("Edges", value: "\(stats.edges)")
                LabeledContent("Genres", value: "\(stats.genres)")
                LabeledContent("Tags", value: "\(stats.tags)")
                LabeledContent("Max degree", value: "\(stats.maxDegree) (\(stats.maxDegreeNode))")
                LabeledContent(
                    "Avg degree",
                    value: stats.avgDegree.formatted(.number.precision(.fractionLength(2)))
                )
            }

            Section("Scope") {
                Picker("Node cap", selection: $model.nodeCap) {
                    ForEach(Self.caps, id: \.self) { cap in
                        Text(cap.map { "First \($0)" } ?? "Full corpus")
                            .tag(cap)
                    }
                }
                .pickerStyle(.menu)
            }

            Section("Selection") {
                if let id = model.selection {
                    LabeledContent("Selected", value: id)
                    Text("Pinned; the sim re-settled around it.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Click a node to pin it and re-settle around it.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 280)
    }
}
