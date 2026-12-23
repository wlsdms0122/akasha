//
//  StagePickTable.swift
//  Akasha
//

/// The pick node of each reference that may mean more than one stage, made when first read, so every reading of the
/// reference reads one node: of a reference in an event, by the event and where its record writes it, and of the
/// references read at an instant, one for the entity there. A class, as every reader of one world adds to one table; a
/// search drops the picks at instants it makes (`scoped(_:)`).
final class StagePickTable {
    // MARK: - Property
    private let table: PointTable
    /// By event and then the reference's JSON Pointer in the event's record.
    private var nodes: [String: [String: Int]] = [:]
    /// By branch and entity, the pick at each instant read so far, each where it agrees with those before it.
    private var picks: [String?: [String: [(instant: Int, node: Int, agreement: TimeConstraint)]]] = [:]
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    func node(at event: String, field: JSONPointer) -> Int {
        if let node = nodes[event]?[field.text] {
            return node
        }
        
        let node = table.makeNode()
        nodes[event, default: [:]][field.text] = node
        
        return node
    }
    
    /// The node of the stage a reference to `entity` without `stage` means in `branch` at the instant `instant`, where
    /// it agrees with each pick of the entity read there before it, as a history picks one stage at one instant.
    func node(of entity: String, at instant: Int, in branch: String?) -> (node: Int, agreement: TimeConstraint) {
        let known = picks[branch]?[entity] ?? []
        if let found = known.first(where: { $0.instant == instant }) {
            return (node: found.node, agreement: found.agreement)
        }
        
        let node = table.makeNode()
        let agreement = known.reduce(TimeConstraint.always) { agreement, other in
            agreement.and(Self.agreement(instant, node, other.instant, other.node))
        }
        picks[branch, default: [:]][entity, default: []].append((instant: instant, node: node, agreement: agreement))
        
        return (node: node, agreement: agreement)
    }
    
    /// Whether a pick of the entity is read at an instant of `branch`.
    func isRead(_ entity: String, in branch: String?) -> Bool {
        picks[branch]?[entity] != nil
    }
    
    /// What `read` gives, the picks at instants it reads made for it alone: the table keeps those made before.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        let outer = picks
        defer { picks = outer }
        
        return try read()
    }
    
    // MARK: - Private
    /// That two picks agree: their instants differ, or they are one instant and one stage. The alternatives exclude
    /// each other, so where the bounds order the two instants one alone is left.
    private static func agreement(_ instant: Int, _ node: Int, _ other: Int, _ otherNode: Int) -> TimeConstraint {
        TimeConstraint(alternatives: [
            [.difference(from: instant, to: other, most: Bound(0, isStrict: true))],
            [.difference(from: other, to: instant, most: Bound(0, isStrict: true))],
            [
                .difference(from: instant, to: other, most: Bound(0)),
                .difference(from: other, to: instant, most: Bound(0)),
                .difference(from: node, to: otherNode, most: Bound(0)),
                .difference(from: otherNode, to: node, most: Bound(0))
            ]
        ])
    }
}
