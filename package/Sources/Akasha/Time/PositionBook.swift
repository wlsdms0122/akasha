//
//  PositionBook.swift
//  Akasha
//

/// The positions of free movers' stages that readings read at instants other than their own: one node for each stage
/// and instant, the one `ChoiceTable` keeps where the records read one there, and, as a history fixes one position at
/// an instant, where it agrees with each other position of the stage. A class, as every reading of one branch shares
/// it, so readings searched together read one position at one instant.
final class PositionBook {
    // MARK: - Property
    private let choices: ChoiceTable
    private let table: PointTable
    /// By stage, the instants and positions read so far, the records' anchors and presences first, each with where it
    /// agrees with those before it.
    private var read: [StageKey: [(instant: Int, position: Int, agreement: TimeConstraint)]] = [:]
    
    // MARK: - Initializer
    init(choices: ChoiceTable, table: PointTable) {
        self.choices = choices
        self.table = table
    }
    
    // MARK: - Public
    /// The node of the stage's position at the instant `node`, and where it agrees with each other position of the
    /// stage: those read before it, and the one the reading reads at its own instant (`own`).
    func position(
        of key: StageKey,
        at node: Int,
        own: (node: Int, positions: [StageKey: Int])?
    ) -> (node: Int, agreement: TimeConstraint) {
        let owned = own.flatMap { own in own.positions[key].map { (instant: own.node, position: $0) } }
        if let owned, owned.instant == node {
            return (node: owned.position, agreement: .always)
        }
        
        let entry = entry(of: key, at: node)
        guard let owned else { return (node: entry.position, agreement: entry.agreement) }
        
        let agreement = Self.agreement(node, entry.position, owned.instant, owned.position)
        
        return (node: entry.position, agreement: entry.agreement.and(agreement))
    }
    
    // MARK: - Private
    /// The stage's position at the instant `node` as the book keeps it, made where none is kept yet.
    private func entry(of key: StageKey, at node: Int) -> (position: Int, agreement: TimeConstraint) {
        var known = read[key] ?? known(of: key)
        if let found = known.first(where: { $0.instant == node }) {
            return (position: found.position, agreement: found.agreement)
        }
        
        let position = table.makeNode()
        let agreement = known.reduce(TimeConstraint.always) { agreement, other in
            agreement.and(Self.agreement(node, position, other.instant, other.position))
        }
        known.append((instant: node, position: position, agreement: agreement))
        read[key] = known
        
        return (position: position, agreement: agreement)
    }
    
    /// The positions of the stage the records read, at their anchors and presences.
    private func known(of key: StageKey) -> [(instant: Int, position: Int, agreement: TimeConstraint)] {
        var known = choices.anchors(of: key).map { anchor in
            (instant: table.node(anchor), position: choices.position(of: key, at: anchor))
        }
        known += choices.presences(of: key)
        
        return known.map { (instant: $0.instant, position: $0.position, agreement: TimeConstraint.always) }
    }
    
    /// That two positions agree: their instants differ, or they are one instant and one place. The alternatives
    /// exclude each other, so where the bounds order the two instants one alone is left.
    private static func agreement(_ node: Int, _ position: Int, _ other: Int, _ otherPosition: Int) -> TimeConstraint {
        TimeConstraint(alternatives: [
            [.difference(from: node, to: other, most: Bound(0, isStrict: true))],
            [.difference(from: other, to: node, most: Bound(0, isStrict: true))],
            [
                .difference(from: node, to: other, most: Bound(0)),
                .difference(from: other, to: node, most: Bound(0)),
                .difference(from: position, to: otherPosition, most: Bound(0)),
                .difference(from: otherPosition, to: position, most: Bound(0))
            ]
        ])
    }
}
