import SwiftUI
import ForceGraph

/// The live force-tunable knobs (k_r, k_s, rest length, gravity, θ,
/// velocityDecay, alphaDecay) plus a reset. Extracted to its own `View`
/// (swiftui-pro: prefer extracted views over `@ViewBuilder` props) since it is
/// the largest, most self-contained part of the inspector and binds straight
/// into the shared `GraphController.parameters`.
struct LabForcesSection: View {
    @Bindable var controller: GraphController

    var body: some View {
        Section("Forces") {
            knob(
                "Repulsion k_r", value: $controller.parameters.repulsion,
                range: 200...4_000, step: 50, fraction: 0
            )
            knob(
                "Spring k_s", value: $controller.parameters.springStiffness,
                range: 0.02...0.6, step: 0.01, fraction: 2
            )
            knob(
                "Rest length L", value: $controller.parameters.restLength,
                range: 16...140, step: 2, fraction: 0
            )
            knob(
                "Gravity k_g", value: $controller.parameters.gravity,
                range: 0...0.2, step: 0.005, fraction: 3
            )
            knob(
                "Theta θ", value: $controller.parameters.theta,
                range: 0.3...1.5, step: 0.05, fraction: 2
            )
            knob(
                "Velocity decay", value: $controller.parameters.velocityDecay,
                range: 0.1...0.95, step: 0.05, fraction: 2
            )
            knob(
                "Alpha decay", value: $controller.parameters.alphaDecay,
                range: 0.005...0.1, step: 0.001, fraction: 3
            )
            Button("Reset forces", action: resetForces)
                .font(.caption)
        }
    }

    private func resetForces() {
        controller.parameters = .default
    }

    @ViewBuilder
    private func knob(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        fraction: Int
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(value.wrappedValue, format: .number.precision(.fractionLength(fraction)))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: step)
        }
    }
}
