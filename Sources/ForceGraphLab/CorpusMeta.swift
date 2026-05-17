import Foundation

/// The opaque per-node `Value` payload the Lab attaches to every node.
///
/// Exercises the library's generic `Value` channel: the library never
/// inspects this; only the Lab's `style` callback and the inspector do (e.g.
/// genres vs tags get different treatment) while the library's built-in
/// default stays pure hash→hue.
struct CorpusMeta: Sendable, Hashable {
    enum Kind: String, Sendable {
        case genre
        case tag
    }

    let kind: Kind
    /// Genre family (genre nodes) — e.g. "rock".
    let family: String?
    /// Tag facet (tag nodes) — e.g. "mood".
    let facet: String?
    let popularity: Double
}
