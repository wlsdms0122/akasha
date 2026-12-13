//
//  PositionBook.swift
//  Akasha
//

/// The positions of the stages whose position may decide `located`, which every reading reads: one node for each stage
/// and instant, the one `ChoiceTable` keeps at an anchor, where it agrees with each other position of the stage, as a
/// history fixes one position at an instant, and the rules that bind every position of a stage, read before or after
/// them. A class, as every reading shares it; a search drops the entries and rules it makes (`scoped(_:)`).
final class PositionBook {
    // MARK: - Property
    private let choices: ChoiceTable
    private let table: PointTable
    private let containment: PlaceContainment
    /// By branch and stage, the instants and positions read so far, the records' anchors and presences first, each
    /// with the anchor whose choice it is and where it agrees with those before it and meets the rules made before it.
    private var read: [
        String?: [StageKey: [(instant: Int, anchor: TimePoint?, position: Int, agreement: TimeConstraint)]]
    ] = [:]
    /// By branch and stage, each rule with the truth node where it binds.
    private var rules: [String?: [StageKey: [(node: Int, rule: PositionRule)]]] = [:]
    
    // MARK: - Initializer
    init(choices: ChoiceTable, table: PointTable, containment: PlaceContainment) {
        self.choices = choices
        self.table = table
        self.containment = containment
    }
    
    // MARK: - Public
    /// The node of the position in `branch` of the stage at the instant `node`, or at `anchor`'s point, `given` where
    /// none is read there yet and it is given, and where it agrees with each other position of the stage read before
    /// it and meets each rule made before it, as `meeting` reads a rule at an instant, anchor and position; one the
    /// records do not read also lies where `allowing` puts a position at an instant. `nil` for a stage whose position
    /// decides nothing (`isPositioned(_:)`).
    func position(
        of key: StageKey,
        at node: Int,
        anchor: TimePoint?,
        given: Int? = nil,
        in branch: String?,
        allowing: (Int, Int) -> TimeConstraint,
        meeting: (PositionRule, Int, TimePoint?, Int) -> TimeConstraint
    ) -> (node: Int, agreement: TimeConstraint)? {
        guard isPositioned(key) else { return nil }
        
        let choices = choices.reading(in: branch)
        var known = read[branch]?[key] ?? known(of: key, in: choices)
        let found = anchor.map { point in known.first { $0.anchor == point } } ?? known.first { $0.instant == node }
        if let found {
            return (node: found.position, agreement: found.agreement)
        }
        
        // At an anchor no record reads, the position is a choice the reading makes (`ChoiceLog`).
        let position = given ?? anchor.map { choices.position(of: key, at: $0) } ?? table.makeNode()
        var agreement = known.reduce(TimeConstraint.always) { agreement, other in
            agreement.and(Self.agreement(node, position, other.instant, other.position))
        }
        let index = known.count
        known.append((instant: node, anchor: anchor, position: position, agreement: agreement))
        read[branch, default: [:]][key] = known
        // A rule reads positions too, which find this one, made, before it meets the rules.
        for made in rules[branch]?[key] ?? [] {
            let unbound = ChoiceTable.truth(of: made.node, isNegated: true)
            agreement = agreement.and(unbound.or(meeting(made.rule, node, anchor, position)))
        }
        // The records' constraints hold the positions they read where `allowing` puts them (`RecordTimeReader`), so
        // only one made here meets it here, once.
        agreement = agreement.and(allowing(position, node))
        read[branch]?[key]?[index].agreement = agreement
        
        return (node: position, agreement: agreement)
    }
    
    /// Makes `rule` bind every position of the stage in `branch` where a truth node of its own is true: a position
    /// read later meets it there, as `meeting` reads it. The constraint that the node is true and that the positions
    /// read so far meet the rule; `.always` for a stage whose position decides nothing (`isPositioned(_:)`).
    func binding(
        _ key: StageKey,
        in branch: String?,
        by rule: PositionRule,
        meeting: (PositionRule, Int, TimePoint?, Int) -> TimeConstraint
    ) -> TimeConstraint {
        guard isPositioned(key) else { return .always }
        
        let known = read[branch]?[key] ?? known(of: key, in: choices.reading(in: branch))
        read[branch, default: [:]][key] = known
        let node = table.makeNode()
        rules[branch, default: [:]][key, default: []].append((node: node, rule: rule))
        
        // The positions the rule reads while it binds these are read after it is made, and meet it.
        return known.reduce(ChoiceTable.truth(of: node, isNegated: false)) { result, entry in
            result.and(meeting(rule, entry.instant, entry.anchor, entry.position))
        }
    }
    
    /// What `read` gives, the positions it reads and the rules it makes made for it alone: the book keeps those made
    /// before.
    func scoped<Result>(_ read: () -> Result) -> Result {
        let outer = (read: self.read, rules: rules)
        defer {
            self.read = outer.read
            rules = outer.rules
        }
        
        return read()
    }
    
    // MARK: - Private
    /// Whether the stage's position may decide `located`: a place no `location` effect moves has a lasting stay at the
    /// place `within` names, or at none, that holds every instant of its stage, and so has none.
    private func isPositioned(_ key: StageKey) -> Bool {
        containment.run(of: key.entity) == nil || containment.free.contains(key.entity)
    }
    
    /// The positions of the stage the records read, at their anchors and presences, each agreeing with those before.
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
        var known: [(instant: Int, anchor: TimePoint?, position: Int, agreement: TimeConstraint)] = []
        for entry in anchored + present {
            let agreement = known.reduce(TimeConstraint.always) { agreement, other in
                agreement.and(Self.agreement(entry.instant, entry.position, other.instant, other.position))
            }
            known.append((instant: entry.instant, anchor: entry.anchor, position: entry.position, agreement: agreement))
        }
        
        return known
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
