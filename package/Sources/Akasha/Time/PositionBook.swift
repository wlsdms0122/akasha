//
//  PositionBook.swift
//  Akasha
//

/// The positions of free movers' stages, which every reading reads, at its own instant too: one node for each stage
/// and instant, the one `ChoiceTable` keeps at an anchor, and, as a history fixes one position at an instant, where it
/// agrees with each other position of the stage. A class, as every reading shares it, so readings searched together
/// read one position at one instant; a search drops the entries it makes (`scoped(_:)`).
final class PositionBook {
    // MARK: - Property
    private let choices: ChoiceTable
    private let table: PointTable
    /// The places a `location` effect moves (`PlaceContainment.free`).
    private let free: Set<String>
    /// By branch and stage, the instants and positions read so far, the records' anchors and presences first, each
    /// with the anchor whose choice it is and where it agrees with those before it.
    private var read: [
        String?: [StageKey: [(instant: Int, anchor: TimePoint?, position: Int, agreement: TimeConstraint)]]
    ] = [:]
    
    // MARK: - Initializer
    init(choices: ChoiceTable, table: PointTable, free: Set<String>) {
        self.choices = choices
        self.table = table
        self.free = free
    }
    
    // MARK: - Public
    /// The node of the position in `branch` of a free mover's stage at the instant `node`, or at `anchor`'s point, and
    /// where it agrees with each other position of the stage read before it; `nil` for a stage of another entity.
    func position(
        of key: StageKey,
        at node: Int,
        anchor: TimePoint?,
        in branch: String?
    ) -> (node: Int, agreement: TimeConstraint)? {
        guard free.contains(key.entity) else { return nil }
        
        let choices = choices.reading(in: branch)
        var known = read[branch]?[key] ?? known(of: key, in: choices)
        let found = anchor.map { given in known.first { $0.anchor == given } } ?? known.first { $0.instant == node }
        if let found {
            return (node: found.position, agreement: found.agreement)
        }
        
        // At an anchor no record reads, the position is a choice the reading makes (`ChoiceLog`).
        let position = anchor.map { choices.position(of: key, at: $0) } ?? table.makeNode()
        let agreement = known.reduce(TimeConstraint.always) { agreement, other in
            agreement.and(Self.agreement(node, position, other.instant, other.position))
        }
        known.append((instant: node, anchor: anchor, position: position, agreement: agreement))
        read[branch, default: [:]][key] = known
        
        return (node: position, agreement: agreement)
    }
    
    /// What `read` gives, the positions it reads made for it alone: the book keeps those made before.
    func scoped<Result>(_ read: () -> Result) -> Result {
        let outer = self.read
        defer { self.read = outer }
        
        return read()
    }
    
    // MARK: - Private
    /// The positions of the stage the records read, at their anchors and presences.
    private func known(
        of key: StageKey,
        in choices: ChoiceTable
    ) -> [(instant: Int, anchor: TimePoint?, position: Int, agreement: TimeConstraint)] {
        let anchored = choices.anchors(of: key).map { anchor in
            (instant: table.node(anchor), anchor: Optional(anchor), position: choices.position(of: key, at: anchor))
        }
        let present = choices.presences(of: key).map { presence in
            (instant: presence.instant, anchor: TimePoint?.none, position: presence.position)
        }
        
        return (anchored + present).map {
            (instant: $0.instant, anchor: $0.anchor, position: $0.position, agreement: TimeConstraint.always)
        }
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
