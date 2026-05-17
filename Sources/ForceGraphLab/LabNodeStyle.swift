import SwiftUI
import ForceGraph

/// The Lab's `style` callback. Demonstrates the library's caller-override
/// hook and the generic `Value` payload: the built-in default stays pure
/// hash→hue, but the Lab differentiates genres from tags (tags read as
/// lighter, smaller "facet" chips) while still keeping the stable hue.
enum LabNodeStyle {
    static func resolve(
        _ node: GraphNode<CorpusMeta>,
        _ context: NodeContext,
        scheme: ColorScheme
    ) -> NodeStyle {
        var style = NodeStyle.hashHue(node.label, context, scheme: scheme)

        if node.value.kind == .tag {
            // Tags: a touch smaller and softer so genres read as the primary
            // structure. Distance/selection roles from the default still win.
            if !context.isSelected && context.distanceFromSelection == nil {
                style.fontSize = min(style.fontSize, 12)
                style.fontWeight = .medium
                style.opacity *= 0.92
            }
        }
        return style
    }
}
