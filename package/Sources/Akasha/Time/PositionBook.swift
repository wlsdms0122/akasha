//
//  PositionBook.swift
//  Akasha
//

/// The positions of the stages whose position may decide `located`, which every reading reads: one node for each stage
/// and instant, the one `ChoiceTable` keeps at an anchor, where it agrees with each other position of the stage, as a
/// history fixes one position at an instant, the rules that bind every position of a stage, read before or after
/// them, and where each position it makes lies in every history. Beside them one node for each value of `located` read,
/// as a history gives it one. A class, as every reading shares it; a search drops what it makes (`scoped(_:)`).
final class PositionBook {
    // MARK: - Property
    /// A position read: its instant, the anchor or the event taken part in whose choice it is, where it agrees with
    /// those before it and meets the rules made before it, with the definitions those rules read, and where it lies,
    /// `.always` for one the records read.
    typealias Entry = (
        instant: Int,
        anchor: TimePoint?,
        event: String?,
        position: Int,
        agreement: DefinitionalForm,
        allowed: TimeConstraint
    )
    
    private let choices: ChoiceTable
    private let table: PointTable
    private let containment: PlaceContainment
    /// By branch and stage, the positions read so far, the records' anchors and presences first.
    private var read: [String?: [StageKey: [Entry]]] = [:]
    /// By branch and stage, each rule with the truth node where it binds.
    private var rules: [String?: [StageKey: [(node: Int, rule: PositionRule)]]] = [:]
    /// Where each position read at an anchor while noting lies, in the order first read; `nil` while not.
    private var allowed: [(position: Int, constraint: TimeConstraint)]?
    /// By branch and place, the nodes of its rank at the instants read so far, each where it agrees with those before.
    private var ranks: [String?: [String: [(instant: Int, rank: Int, agreement: [TimeConstraint])]]] = [:]
    /// By branch, entity, the stage its reference names, place and instant, the node of the value of `located`.
    private var located: [[String?]: Int] = [:]
    
    // MARK: - Initializer
    init(choices: ChoiceTable, table: PointTable, containment: PlaceContainment) {
        self.choices = choices
        self.table = table
        self.containment = containment
    }
    
    // MARK: - Public
    /// The node of the position in `branch` of the stage at the instant `node`, or at `anchor`'s point, `given` where
    /// none is read there yet, where it agrees with each other position of the stage read before it and meets each
    /// rule made before it, and `allowed`, where `allowing` puts one the records do not
    /// read, which holds whether or not the stage holds the instant. `nil` where the position decides nothing.
    func position(
        of key: StageKey,
        at node: Int,
        anchor: TimePoint?,
        given: Int? = nil,
        in branch: String?,
        allowing: (Int, Int) -> TimeConstraint
    ) -> Entry? {
        guard isPositioned(key) else { return nil }
        
        let choices = choices.reading(in: branch)
        var known = read[branch]?[key] ?? known(of: key, in: choices)
        let found = anchor.map { point in known.first { $0.anchor == point } } ?? known.first { $0.instant == node }
        if let found {
            note(found, of: key, in: choices)
            
            return found
        }
        
        // At an anchor no record reads, the position is a choice the reading makes (`ChoiceLog`).
        let position = given ?? anchor.map { choices.position(of: key, at: $0) } ?? table.makeNode()
        var agreement = DefinitionalForm(known.reduce(TimeConstraint.always) { agreement, other in
            agreement.and(Self.agreement(node, position, other.instant, other.position))
        })
        // The records' constraints hold the positions they read where `allowing` puts them (`RecordTimeReader`).
        let allowed = allowing(position, node)
        let index = known.count
        known.append((
            instant: node,
            anchor: anchor,
            event: nil,
            position: position,
            agreement: agreement,
            allowed: allowed
        ))
        read[branch, default: [:]][key] = known
        if given == nil {
            note(allowedOf: known[index])
        }
        // A rule reads positions too, which find this one, made, before it meets the rules.
        for made in rules[branch]?[key] ?? [] {
            let unbound = DefinitionalForm(ChoiceTable.truth(of: made.node, isNegated: true))
            agreement = agreement.and(unbound.or(made.rule.meeting(node, anchor, position)))
        }
        known[index].agreement = agreement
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
    
    /// The node of the value in `branch` of `located` of the reference at `place` at the instant `node`: true where it
    /// is `true` and false where it is `false`, whichever reading says so.
    func value(
        ofLocated entity: String,
        stage: String?,
        at place: String,
        when node: Int,
        in branch: String?
    ) -> Int {
        let name = [branch, entity, stage, place, String(node)]
        let value = located[name] ?? table.makeNode()
        located[name] = value
        
        return value
    }
    
    /// Makes `rule` bind every position of the stage in `branch` where a truth node of its own is true: a position
    /// read later meets it there. The constraints that the node is true and that the positions
    /// read so far meet the rule, with the definitions that reads; none for a stage whose position decides nothing
    /// (`isPositioned(_:)`).
    func binding(
        _ key: StageKey,
        in branch: String?,
        by rule: PositionRule
    ) -> [TimeConstraint] {
        guard isPositioned(key) else { return [] }
        
        let known = read[branch]?[key] ?? known(of: key, in: choices.reading(in: branch))
        read[branch, default: [:]][key] = known
        let node = table.makeNode()
        rules[branch, default: [:]][key, default: []].append((node: node, rule: rule))
        
        // The positions the rule reads while it binds these are read after it is made, and meet it.
        var result = DefinitionalForm(ChoiceTable.truth(of: node, isNegated: false))
        for entry in known {
            note(entry, of: key, in: choices.reading(in: branch))
            result = result.and(rule.meeting(entry.instant, entry.anchor, entry.position))
        }
        
        return result.constraints
    }
    
    /// What `read` gives, the positions, ranks and values it reads and the rules it makes made for it alone: the book
    /// keeps those made before.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        let outer = (read: self.read, rules: rules, ranks: ranks, located: located)
        defer {
            self.read = outer.read
            rules = outer.rules
            ranks = outer.ranks
            located = outer.located
        }
        
        return try read()
    }
    
    /// What `read` gives, and where each position it reads at an anchor lies, as `allowing` puts it, in the order first
    /// read: such a position is a choice of the reading, read in every history of a side. None for one the records'
    /// constraints hold there.
    func noting<Result>(_ read: () -> Result) -> (result: Result, allowed: [TimeConstraint]) {
        let outer = allowed
        allowed = []
        let result = read()
        let inner = allowed ?? []
        allowed = outer
        
        return (result: result, allowed: inner.map(\.constraint))
    }
    
    // MARK: - Private
    /// Whether the stage's position may decide `located`: a place no `location` effect moves has a lasting stay at the
    /// place `within` names, or at none, that holds every instant of its stage, and so has none.
    private func isPositioned(_ key: StageKey) -> Bool {
        containment.run(of: key.entity) == nil || containment.free.contains(key.entity)
    }
    
    /// Notes the choice whose position it is as one the reading reads.
    private func note(_ entry: Entry, of key: StageKey, in choices: ChoiceTable) {
        if let anchor = entry.anchor {
            choices.note(positionOf: key, at: anchor, node: entry.position)
            note(allowedOf: entry)
        }
        if let event = entry.event {
            choices.note(presenceOf: key, at: event)
        }
    }
    
    /// Notes where the position lies, each once, while noting.
    private func note(allowedOf entry: Entry) {
        guard
            entry.anchor != nil,
            !entry.allowed.isAlways,
            allowed?.contains(where: { $0.position == entry.position }) == false
        else {
            return
        }
        
        allowed?.append((position: entry.position, constraint: entry.allowed))
    }
    
    /// The positions of the stage the records read, at their anchors and presences, each agreeing with those before.
    private func known(
        of key: StageKey,
        in choices: ChoiceTable
    ) -> [Entry] {
        let anchored = choices.anchors(of: key).map { anchor in
            (
                instant: table.node(anchor.point),
                anchor: Optional(anchor.point),
                event: String?.none,
                position: anchor.position
            )
        }
        let present = choices.presences(of: key).map { presence in
            (
                instant: presence.instant,
                anchor: TimePoint?.none,
                event: Optional(presence.event),
                position: presence.position
            )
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
                event: entry.event,
                position: entry.position,
                agreement: DefinitionalForm(agreement),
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
