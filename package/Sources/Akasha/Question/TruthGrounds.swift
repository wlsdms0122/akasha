//
//  TruthGrounds.swift
//  Akasha
//

/// What decides a `truth` item: for `true` or `false` the records a deletion filter leaves, for `open` the readings
/// that tell the histories with the proposition true from those with it false.
struct TruthGrounds {
    // MARK: - Property
    /// The forms of grounds and what they hold, as help gives them, a line inside another indented by two more spaces.
    static let forms = [
        #"{"records": [<id>]}: for "true" or "false", records whose time constraints "#
            + "alone give the item that truth, with every effect of the world read, so the event whose effect "
            + "made it so may not be among them",
        #"{"true": [<projection>], "false": [<projection>]}: for "open", what the histories in which it is true "#
            + "hold apart from those in which it is false",
        #"<projection> is {"of": <thing>, "values": <values>}: a thing whose values differ on the two sides, and "#
            + "its values over the histories of this side. A thing that the proposition reads in another branch than "
            + #"the item's holds "branch": <id> too. A thing, and its values, is one of:"#,
        #"  {"event": <id>, "point": "start" | "end"} or {"mark": <name>}: an event's point or a mark's; its range"#,
        #"  {"entry": {"event": <id>, "index": <integer>, "point": "from" | "to"}}: the point the from or the to of "#
            + "the event's participant entry at index, from 0, places; its range",
        #"  {"lapse": {"event": <id>, "index": <integer>}}: the point of the lapse of the event's effect at index; "#
            + "its range, null where the effect's stage reaches it in no history",
        #"  {"calendar": <id>, "era"?: <name>} or {"recurrence": <id>}: a calendar's or an era's start, or a "#
            + "recurrence's first point; its range",
        #"  {"length": [<anchor>, <anchor>]}: the time from the first point to the second; its length"#,
        #"  {"comes": {"entity": <id>, "stage"?: <id> | null, "knows" | "believes": <event id or proposition>}}: "#
            + "whether the entity came to know or believe it through no recorded way, or, where two of its stages "
            + "are not on one line, each stage, with stage; [<boolean>]",
        #"  {"came": {"entity": <id>, "stage"?: <id> | null, "knows" | "believes": <event id or proposition>}}: "#
            + "the instant it came to so; its range, null where it did in no history",
        #"  {"position": {"entity": <id>, "stage": <id>, "at": <anchor>}}: where the stage is at the point, where "#
            + "its stays do not decide it; [<place id> | null], null for somewhere no record names",
        #"  {"initial": <fluent without value>}: the fluent's value before its first change; for an attribute "#
            + #"[<value> | null], null for none of the values the records give it, and for a relation [<boolean> | "#
            + #"{"value": <value>}], {"value": <value>} where it holds with that value, true where it holds without "#
            + "one, false where it does not hold",
        #"  {"referent": {"entity": <id>, "at": <anchor>}}: the stage a reference without stage means at the "#
            + "point; [<id> | null], the stages it means there, by the event of their start, null for a first "
            + "stage with none recorded",
        #"  {"stop": {"entity": <id>, "event": <id>}}: the stage a stop without stage belongs to; [<id> | null], "#
            + "written the same way",
        #"  {"personal": {"entity": <id>, "stage": <id> | null, "at": <anchor>}}: the stage's personal time at the "#
            + "point; its length",
        #"  {"did": {"entity": <id>, "stage": <id> | null, "event": <id>, "role"?: <string>}}: whether the stage "#
            + "took part in an event with others, in the role where given; [<boolean>]",
        #"  {"present": {"entity": <id>, "stage": <id> | null, "event": <id>}}: an instant the stage was at that "#
            + "event; its range, null where it took part in no history",
        #"  {"text": <string>}: a text proposition without truth; [<boolean>]"#
    ]
    
    /// The world with the question's marks placed.
    private let world: WorldHistory
    /// The names of the marks, by the ids of their events.
    private let marks: [String: String]
    /// The ids of the records in the subset, with the marks' own, where the question gives `subset`.
    private let subset: Set<String>?
    
    // MARK: - Initializer
    init(world: WorldHistory, marks: [String: String], subset: Set<String>?) {
        self.world = world
        self.marks = marks
        self.subset = subset
    }
    
    // MARK: - Public
    /// The grounds of an item of this truth in `branch`; `nil` for `undecided`, which has none, and for `open` where a
    /// search reading a side stops at its limit or finds no placement it confirms.
    func grounds(of item: TruthItem, truth: Truth, in branch: String?) -> JSONValue? {
        switch truth {
        case .true, .false:
            let records = self.records(deciding: item.proposition, as: truth, in: branch)
            
            return .object(JSONObject(distinct: [
                JSONMember(name: "records", value: .array(records.map { .string($0) }))
            ]))
            
        case .open:
            return sides(of: item, in: branch)
            
        case .undecided:
            return nil
        }
    }
    
    // MARK: - Private
    /// The set a deletion filter leaves of the records that make a constraint, or of those in the subset: it drops each
    /// in ascending code point order where the rest still give the truth. The marks always stay and are not listed.
    /// As in `TimePhase.minimalConflict`, the next record kept is found by halving, as more records decide more.
    private func records(deciding proposition: Proposition, as truth: Truth, in branch: String?) -> [String] {
        let records = world.supervaluation.ids.filter { id in marks[id] == nil && (subset?.contains(id) ?? true) }
        var kept: [String] = []
        // The kept records and the records from `start` on give the truth.
        var start = records.startIndex
        while start < records.endIndex, !gives(truth, of: proposition, over: kept, in: branch) {
            // The kept records and those from `low` on give it; those from `high` on do not.
            var low = start
            var high = records.endIndex
            while high - low > 1 {
                let middle = low + (high - low) / 2
                if gives(truth, of: proposition, over: kept + records[middle...], in: branch) {
                    low = middle
                } else {
                    high = middle
                }
            }
            kept.append(records[low])
            start = low + 1
        }
        
        return kept
    }
    
    /// Whether the records with the marks give the truth; a search stopped at its limit gives none.
    private func gives(_ truth: Truth, of proposition: Proposition, over ids: [String], in branch: String?) -> Bool {
        let subset = Set(ids).union(marks.keys)
        
        return world.supervaluation.truth(of: proposition, in: branch, over: subset) == truth
    }
    
    /// The readings of each side, as `readings(of:in:)` gives them; `nil` where a search stops at its limit, as a
    /// value it leaves unread may be one the other side lacks. The sides are read under limits of their own, so that
    /// a search stopped there is told from work done before, and each limit reached is recorded in the command's.
    private func sides(of item: TruthItem, in branch: String?) -> JSONValue? {
        let limits = ResourceLimits.current
        let reading = limits.renewed
        defer { limits.record(reading.reached) }
        
        return ResourceLimits.$current.withValue(reading) {
            let sides = readings(of: item, in: branch)
            
            return reading.reached.contains { $0 == .visits || $0 == .solutions } ? nil : sides
        }
    }
    
    /// The readings of each side, where the proposition is true and where it is false, each listed where the other
    /// side's values of its thing differ, ordered by thing. An `in` is read as what it holds, in the branch it names.
    private func readings(of item: TruthItem, in branch: String?) -> JSONValue? {
        var proposition = item.proposition
        var branch = branch
        while case let .holdsIn(named, inner) = proposition {
            proposition = inner
            branch = named
        }
        let reader = GroundReader(
            proposition: proposition,
            marks: marks,
            world: world,
            branch: branch,
            written: WrittenPropositions(
                canon: world.canon,
                item: item.written,
                marks: Dictionary(marks.map { ($0.value, $0.key) }) { first, _ in first }
            )
        )
        let supervaluation = world.supervaluation
        guard
            let holding = try? supervaluation.side(
                of: proposition,
                isNegated: false,
                in: branch,
                reading: { try reader.readings(over: $0, isNegated: false) }
            ),
            let failing = try? supervaluation.side(
                of: proposition,
                isNegated: true,
                in: branch,
                reading: { try reader.readings(over: $0, isNegated: true) }
            )
        else { return nil }
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "true", value: .array(differing(holding, from: failing).map(\.json))),
            JSONMember(name: "false", value: .array(differing(failing, from: holding).map(\.json)))
        ]))
    }
    
    /// The readings of `own` whose thing `other` reads with other values or does not read, ordered by thing.
    private func differing(_ own: [GroundReading], from other: [GroundReading]) -> [GroundReading] {
        let values = Dictionary(other.map { ($0.key, $0.values) }) { first, _ in first }
        
        return own
            .filter { values[$0.key] != $0.values }
            .sorted { $0.key.text.utf8.lexicographicallyPrecedes($1.key.text.utf8) }
    }
}
