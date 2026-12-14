//
//  PositionBook.swift
//  Akasha
//

/// The positions of the stages whose position may decide `located`, which every reading reads: one node for each stage
/// and instant, the one `ChoiceTable` keeps at an anchor, where it agrees with each other position of the stage, as a
/// history fixes one position at an instant, the rules that bind every position of a stage, read before or after
/// them, and where each position it makes lies in every history. A class, as every reading shares it; a search drops
/// the entries and rules it makes (`scoped(_:)`).
final class PositionBook {
    // MARK: - Property
    /// A position read: its instant, the anchor whose choice it is, where it agrees with those before it and meets the
    /// rules made before it, the definitions those rules read, held beside it, and where it lies, `.always` for one
    /// the records read.
    typealias Entry = (
        instant: Int,
        anchor: TimePoint?,
        position: Int,
        agreement: TimeConstraint,
        definitions: [TimeConstraint],
        allowed: TimeConstraint
    )
    /// Where a rule binds no position or the position meets it, and the definitions of the nodes that reads.
    typealias Meeting = (PositionRule, Int, TimePoint?, Int) -> (met: TimeConstraint, definitions: [TimeConstraint])
    
    private let choices: ChoiceTable
    private let table: PointTable
    private let containment: PlaceContainment
    /// By branch and stage, the positions read so far, the records' anchors and presences first.
    private var read: [String?: [StageKey: [Entry]]] = [:]
    /// By branch and stage, each rule with the truth node where it binds.
    private var rules: [String?: [StageKey: [(node: Int, rule: PositionRule)]]] = [:]
    /// Where each position made at an anchor lies, in the order made.
    private var allowed: [TimeConstraint] = []
    /// By branch and place, the nodes of its rank at the instants read so far, each where it agrees with those before.
    private var ranks: [String?: [String: [(instant: Int, rank: Int, agreement: [TimeConstraint])]]] = [:]
    
    // MARK: - Initializer
    init(choices: ChoiceTable, table: PointTable, containment: PlaceContainment) {
        self.choices = choices
        self.table = table
        self.containment = containment
    }
    
    // MARK: - Public
    /// The node of the position in `branch` of the stage at the instant `node`, or at `anchor`'s point, `given` where
    /// none is read there yet, where it agrees with each other position of the stage read before it and meets each
    /// rule made before it, as `meeting` reads a rule, and `allowed`, where `allowing` puts one the records do not
    /// read, which holds whether or not the stage holds the instant. `nil` where the position decides nothing.
    func position(
        of key: StageKey,
        at node: Int,
        anchor: TimePoint?,
        given: Int? = nil,
        in branch: String?,
        allowing: (Int, Int) -> TimeConstraint,
        meeting: Meeting
    ) -> Entry? {
        guard isPositioned(key) else { return nil }
        
        let choices = choices.reading(in: branch)
        var known = read[branch]?[key] ?? known(of: key, in: choices)
        let found = anchor.map { point in known.first { $0.anchor == point } } ?? known.first { $0.instant == node }
        if let found {
            return found
        }
        
        // At an anchor no record reads, the position is a choice the reading makes (`ChoiceLog`).
        let position = given ?? anchor.map { choices.position(of: key, at: $0) } ?? table.makeNode()
        var agreement = known.reduce(TimeConstraint.always) { agreement, other in
            agreement.and(Self.agreement(node, position, other.instant, other.position))
        }
        // The records' constraints hold the positions they read where `allowing` puts them (`RecordTimeReader`).
        let allowed = allowing(position, node)
        let index = known.count
        known.append((
            instant: node,
            anchor: anchor,
            position: position,
            agreement: agreement,
            definitions: [],
            allowed: allowed
        ))
        read[branch, default: [:]][key] = known
        if given == nil, anchor != nil {
            self.allowed.append(allowed)
        }
        // A rule reads positions too, which find this one, made, before it meets the rules.
        var definitions: [TimeConstraint] = []
        for made in rules[branch]?[key] ?? [] {
            let unbound = ChoiceTable.truth(of: made.node, isNegated: true)
            let met = meeting(made.rule, node, anchor, position)
            agreement = agreement.and(unbound.or(met.met))
            definitions += met.definitions
        }
        known[index].agreement = agreement
        known[index].definitions = definitions
        read[branch]?[key]?[index] = known[index]
        
        return known[index]
    }
    
    /// The node of the rank in `branch` of `place` at the instant `node`, which orders the places that contain each
    /// other there, where it agrees with each other rank of the place read before it, as a history orders the places at
    /// an instant once: the ranks are equal, or the instants differ, a definition of the two ranks
    /// (`TimeConstraint.defined`).
    func rank(of place: String, at node: Int, in branch: String?) -> (node: Int, agreement: [TimeConstraint]) {
        let known = ranks[branch]?[place] ?? []
        if let found = known.first(where: { $0.instant == node }) {
            return (node: found.rank, agreement: found.agreement)
        }
        
        let rank = table.makeNode()
        let agreement = known.map { other in
            TimeConstraint(
                formula: .any([
                    .all([
                        .atom(.difference(from: rank, to: other.rank, most: Bound(0))),
                        .atom(.difference(from: other.rank, to: rank, most: Bound(0)))
                    ]),
                    .atom(.difference(from: node, to: other.instant, most: Bound(0, isStrict: true))),
                    .atom(.difference(from: other.instant, to: node, most: Bound(0, isStrict: true)))
                ]),
                defined: [rank, other.rank]
            )
        }
        ranks[branch, default: [:]][place, default: []].append((instant: node, rank: rank, agreement: agreement))
        
        return (node: rank, agreement: agreement)
    }
    
    /// Makes `rule` bind every position of the stage in `branch` where a truth node of its own is true: a position
    /// read later meets it there, as `meeting` reads it. The constraint that the node is true and that the positions
    /// read so far meet the rule; `.always` for a stage whose position decides nothing (`isPositioned(_:)`).
    func binding(
        _ key: StageKey,
        in branch: String?,
        by rule: PositionRule,
        meeting: Meeting
    ) -> [TimeConstraint] {
        guard isPositioned(key) else { return [] }
        
        let known = read[branch]?[key] ?? known(of: key, in: choices.reading(in: branch))
        read[branch, default: [:]][key] = known
        let node = table.makeNode()
        rules[branch, default: [:]][key, default: []].append((node: node, rule: rule))
        
        // The positions the rule reads while it binds these are read after it is made, and meet it.
        var result = ChoiceTable.truth(of: node, isNegated: false)
        var definitions: [TimeConstraint] = []
        for entry in known {
            let met = meeting(rule, entry.instant, entry.anchor, entry.position)
            result = result.and(met.met)
            definitions += met.definitions
        }
        
        return [result] + definitions
    }
    
    /// What `read` gives, the positions and ranks it reads and the rules it makes made for it alone: the book keeps
    /// those made before.
    func scoped<Result>(_ read: () -> Result) -> Result {
        let outer = (read: self.read, rules: rules, allowed: allowed, ranks: ranks)
        defer {
            self.read = outer.read
            rules = outer.rules
            allowed = outer.allowed
            ranks = outer.ranks
        }
        
        return read()
    }
    
    /// What `read` gives, and where each position it makes at an anchor lies, as `allowing` puts it, in the order
    /// made: such a position is a choice of the reading, read in every history of a side.
    func noting<Result>(_ read: () -> Result) -> (result: Result, allowed: [TimeConstraint]) {
        let start = allowed.count
        let result = read()
        
        return (result: result, allowed: Array(allowed[start...]))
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
    ) -> [Entry] {
        let anchored = choices.anchors(of: key).map { anchor in
            (instant: table.node(anchor), anchor: Optional(anchor), position: choices.position(of: key, at: anchor))
        }
        let present = choices.presences(of: key).map { presence in
            (instant: presence.instant, anchor: TimePoint?.none, position: presence.position)
        }
        var known: [Entry] = []
        for entry in anchored + present {
            let agreement = known.reduce(TimeConstraint.always) { agreement, other in
                agreement.and(Self.agreement(entry.instant, entry.position, other.instant, other.position))
            }
            // The records' constraints hold each where it lies.
            known.append((
                instant: entry.instant,
                anchor: entry.anchor,
                position: entry.position,
                agreement: agreement,
                definitions: [],
                allowed: .always
            ))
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
