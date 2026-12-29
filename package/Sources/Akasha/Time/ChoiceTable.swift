//
//  ChoiceTable.swift
//  Akasha
//

/// The finite choices a history makes that more than one record may read, one node each, whose distance after node 0
/// names the choice: a truth is `true` after node 0, and the i-th of a key's values, or the place numbered i, after i -
/// 1 and at most i. So every constraint that reads a choice reads the same one, and dropping a record drops what it
/// reads, not the choice. What no record reads gets its nodes where it is first read.
struct ChoiceTable {
    // MARK: - Property
    /// The branch the table reads in, as `StageMap.branch`; `nil` in a world without branches.
    private(set) var branch: String?
    private let canon: Canon
    private let table: PointTable
    private let map: StageMap
    /// By branch, then by the UTF-8 of the string, as JSON strings are equal by their code points.
    private let texts: [String?: [CodePointString: Int]]
    /// By branch and fluent key, the node of its value before its first change; by fluent key, the values its fluents
    /// may hold there (`FluentKey.values`) and then those the records give it, in the order the records give them.
    private let keys: [String?: [FluentKey: Int]]
    private let values: [FluentKey: [JSONValue?]]
    /// By branch, stage and the anchor's point.
    private let positions: [String?: [StageKey: [TimePoint: Int]]]
    /// By branch and entity, then what is known in the order the records name it.
    private let knowings: [String?: [String: [(knowledge: Knowledge, instants: [UnrecordedInstant])]]]
    /// By branch and entity, then what is believed in the order the records name it.
    private let beliefs: [String?: [String: [(proposition: Proposition, instants: [UnrecordedInstant])]]]
    /// By event, stage and role, whether the stage took part, in the role where one is given: one choice in every
    /// branch the event holds in, whose participants are the same in each.
    private let participations: [String: [StageKey: [CodePointString?: Int]]]
    /// By branch, stage and event, an instant at which the stage took part and its position then.
    private let presences: [String?: [StageKey: [String: (instant: Int, position: Int)]]]
    /// The choices made for what no record names.
    private let log = ChoiceLog()
    
    /// The choices the records' constraints read (`recording(_:)`) that a history of `branch` turns on, each once and
    /// with the branch it is read in: those read there, the instants at which an entity came to know or believe in each
    /// branch its lines there pass through, and whether a stage took part in an event of the branch, one choice in
    /// every branch and so read in this one.
    var choices: [(branch: String?, choice: Choice)] {
        var passed: [String: Set<String?>] = [:]
        
        return log.recorded.compactMap { entry in
            switch entry.choice {
            case let .knowing(entity, _, _), let .believing(entity, _, _):
                let branches = passed[entity] ?? Set(self.passed(by: entity).map(\.branch))
                passed[entity] = branches
                
                return branches.contains(entry.branch) ? entry : nil
                
            case let .participation(_, event, _, _):
                guard canon.record(event)?.event?.holds(in: branch) == true else { return nil }
                
                return (branch: branch, choice: entry.choice)
                
            case .text, .initial, .position, .presence:
                return entry.branch == branch ? entry : nil
            }
        }
    }
    
    // MARK: - Initializer
    /// `movers` are the free movers that are not loose (`PlaceContainment`): their positions are read at every anchor a
    /// `located` statement is read at, as what contains a place there may go with them.
    init(canon: Canon, map: StageMap, table: PointTable, movers: Set<String> = []) {
        var texts: [String?: [CodePointString: Int]] = [:]
        var keys: [String?: [FluentKey: Int]] = [:]
        var values: [FluentKey: [JSONValue?]] = [:]
        var positions: [String?: [StageKey: [TimePoint: Int]]] = [:]
        var knowings: [String?: [String: [(knowledge: Knowledge, instants: [UnrecordedInstant])]]] = [:]
        var beliefs: [String?: [String: [(proposition: Proposition, instants: [UnrecordedInstant])]]] = [:]
        var participations: [String: [StageKey: [CodePointString?: Int]]] = [:]
        var presences: [String?: [StageKey: [String: (instant: Int, position: Int)]]] = [:]
        var passed: [String: [String?: Set<String?>]] = [:]
        for branch in map.branches {
            let read = Self.read(
                canon: canon,
                map: map.reading(in: branch),
                table: table,
                movers: movers,
                participations: &participations,
                passed: &passed
            )
            texts[branch] = read.texts
            keys[branch] = read.keys
            values = read.values
            positions[branch] = read.positions
            knowings[branch] = read.knowings
            beliefs[branch] = read.beliefs
            presences[branch] = read.presences
        }
        
        self.branch = map.branches[0]
        self.canon = canon
        self.table = table
        self.map = map
        self.texts = texts
        self.keys = keys
        self.values = values
        self.positions = positions
        self.knowings = knowings
        self.beliefs = beliefs
        self.participations = participations
        self.presences = presences
    }
    
    // MARK: - Public
    /// The same choices, read in `branch`.
    func reading(in branch: String?) -> ChoiceTable {
        var choices = self
        choices.branch = branch
        
        return choices
    }
    
    /// What `read` gives, and the choices it reads, each with the branch it is read in, in the order first read.
    func noting<Result>(_ read: () -> Result) -> (result: Result, read: [(branch: String?, choice: Choice)]) {
        log.noting(read)
    }
    
    /// What `read` gives, reading the records' constraints: the choices it reads are those the records read.
    func recording<Result>(_ read: () -> Result) -> Result {
        log.recording(read)
    }
    
    /// What `read` gives, the choices it reads that no record reads made for it alone.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        try log.scoped(read)
    }
    
    /// Where the `text` proposition without `truth` holds, or where it does not.
    func text(_ text: CodePointString, isNegated: Bool) -> TimeConstraint {
        let node = noted(texts[branch]?[text], as: { .text(text, truth: $0) }) ?? made { choice in
            guard case let .text(other, _) = choice else { return false }
            
            return other == text
        } making: {
            .text(text, truth: table.makeNode())
        }
        
        return truth(of: node, isNegated: isNegated)
    }
    
    /// Where the fluent holds before its first change, or where it does not: of the fluents of its key, the one whose
    /// value the key's node names holds.
    func initial(_ fluent: Fluent, isNegated: Bool) -> TimeConstraint {
        let key = fluent.key
        let given = values[key] ?? key.values
        let read = noted(keys[branch]?[key], as: { .initial(key, values: given, node: $0) })
        let node = read ?? made { choice in
            guard case let .initial(other, _, _) = choice else { return false }
            
            return other == key
        } making: {
            .initial(key, values: given, node: table.makeNode())
        }
        guard let index = given.firstIndex(of: fluent.value) else {
            // Another value lies where none the records give does, among other choices, and may be this one or not,
            // so the negation holds in every placement.
            return isNegated ? .always : TimeConstraint([.difference(from: 0, to: node, most: Bound(0))])
        }
        
        let holding = Self.value(node, at: index, of: given.count)
        
        return isNegated ? holding.negation() : holding
    }
    
    /// Where a key's node names the value at `index` of the `count` values its fluents may hold before their first
    /// change: it lies after `index` and at most `index + 1`, the last value unbounded above. It names none of them at
    /// most 0, so a key of one value, a relation's in a world without `value`, is `true` after 0, as `truth` reads.
    static func value(_ node: Int, at index: Int, of count: Int) -> TimeConstraint {
        var atoms: [TimeAtom] = [.difference(from: node, to: 0, most: Bound(BigInteger(-index), isStrict: true))]
        if index + 1 < count {
            atoms.append(.difference(from: 0, to: node, most: Bound(BigInteger(index + 1))))
        }
        
        return TimeConstraint(atoms)
    }
    
    /// The anchors' points at which a `located` of the records reads the stage's position, with the position's node, in
    /// the order of the nodes.
    func anchors(of stage: StageKey) -> [(point: TimePoint, position: Int)] {
        (positions[branch]?[stage] ?? [:]).sorted { $0.value < $1.value }.map { (point: $0.key, position: $0.value) }
    }
    
    /// Notes the stage's position at an anchor as read in the branch, where a reading has its node (`noting(_:)`).
    func note(positionOf stage: StageKey, at point: TimePoint, node: Int) {
        log.note(.position(stage, at: point, node: node), in: branch)
    }
    
    /// Notes the stage's presence at the event, and whether it took part, as read in the branch, where a reading has
    /// their nodes.
    func note(presenceOf stage: StageKey, at event: String) {
        _ = participation(of: stage, at: event, role: nil)
        _ = presence(of: stage, at: event)
    }
    
    /// The node of the stage's position at `point`, an anchor's point or `nil` for a node of its own.
    func position(of stage: StageKey, at point: TimePoint?) -> Int {
        guard let point else { return table.makeNode() }
        
        let read = noted(positions[branch]?[stage]?[point], as: { .position(stage, at: point, node: $0) })
        
        return read ?? made { choice in
            guard case let .position(other, at, _) = choice else { return false }
            
            return other == stage && at == point
        } making: {
            .position(stage, at: point, node: table.makeNode())
        }
    }
    
    /// Where the position the node names is one of the places numbered `run`, or where it is not.
    func position(_ node: Int, in run: ClosedRange<Int>, isNegated: Bool) -> TimeConstraint {
        Self.position(node, in: run, isNegated: isNegated)
    }
    
    /// A position is the place numbered i (`PlaceContainment`) where its node lies after i - 1 and at most i, and
    /// somewhere no record names where it lies at most 0 or after the last number.
    static func position(_ node: Int, in run: ClosedRange<Int>, isNegated: Bool) -> TimeConstraint {
        let holding = TimeConstraint([
            .difference(from: node, to: 0, most: Bound(BigInteger(1 - run.lowerBound), isStrict: true)),
            .difference(from: 0, to: node, most: Bound(BigInteger(run.upperBound)))
        ])
        
        return isNegated ? holding.negation() : holding
    }
    
    /// The instants at which the entity came to know through no recorded way, in each branch its lines pass through:
    /// one there, or one for each of its stages where its lines there part.
    func instants(of knowledge: Knowledge, by entity: String) -> [UnrecordedInstant] {
        passed(by: entity).flatMap { $0.ownInstants(of: knowledge, by: entity) }
    }
    
    /// The instants at which the entity came to believe the proposition through no recorded way, as those of knowing.
    func instants(believing proposition: Proposition, by entity: String) -> [UnrecordedInstant] {
        passed(by: entity).flatMap { $0.ownInstants(believing: proposition, by: entity) }
    }
    
    /// The node of whether the stage took part in the event, in `role` where one is given, as one none of the event's
    /// participant entries has.
    func participation(of stage: StageKey, at event: String, role: CodePointString?) -> Int {
        if let node = participations[event]?[stage]?[role] {
            log.note(.participation(stage, event: event, role: role, truth: node), in: branch)
            
            return node
        }
        
        // Every branch shares the choice.
        let read = log.first { _, choice -> Int? in
            guard case let .participation(key, at, named, truth) = choice else { return nil }
            
            return key == stage && at == event && named == role ? truth : nil
        }
        if let read {
            return read
        }
        
        let node = table.makeNode()
        log.add(.participation(stage, event: event, role: role, truth: node), in: branch)
        
        return node
    }
    
    /// The nodes of an instant of the event at which the stage, where it took part, was there, and of its position
    /// then.
    func presence(of stage: StageKey, at event: String) -> (instant: Int, position: Int) {
        if let (instant, position) = presences[branch]?[stage]?[event] {
            log.note(.presence(stage, event: event, instant: instant, position: position), in: branch)
            
            return (instant: instant, position: position)
        }
        
        let read = log.first { branch, choice -> (instant: Int, position: Int)? in
            guard case let .presence(key, at, instant, position) = choice, branch == self.branch else { return nil }
            
            return key == stage && at == event ? (instant: instant, position: position) : nil
        }
        if let read {
            return read
        }
        
        let (instant, position) = (table.makeNode(), table.makeNode())
        log.add(.presence(stage, event: event, instant: instant, position: position), in: branch)
        
        return (instant: instant, position: position)
    }
    
    /// The nodes of each position of a stage the records read at the event, at its start or end or at the stage's
    /// presence in it, with the node of its instant, in the order of the positions' nodes.
    func positions(at event: String) -> [(instant: Int, position: Int)] {
        let points = [TimePoint.event(event, .start), .event(event, .end)]
        let anchored = (positions[branch] ?? [:]).values.flatMap { nodes in
            points.compactMap { point in nodes[point].map { (instant: table.node(point), position: $0) } }
        }
        let present = (presences[branch] ?? [:]).values.compactMap { $0[event] }
        
        return (anchored + present).sorted { $0.position < $1.position }
    }
    
    /// Each event the stage may have taken part in, with the nodes of an instant at which it was there, where it took
    /// part, and of its position then, in ascending code point order of the events' ids.
    func presences(of stage: StageKey) -> [(event: String, instant: Int, position: Int)] {
        (presences[branch]?[stage] ?? [:])
            .sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
            .map { (event: $0.key, instant: $0.value.instant, position: $0.value.position) }
    }
    
    /// Where the truth value the node names is `true`, or where it is `false` when negated.
    func truth(of node: Int, isNegated: Bool) -> TimeConstraint {
        Self.truth(of: node, isNegated: isNegated)
    }
    
    /// Where the truth value the node names is `true`, the node lying after node 0, or where it is `false` when
    /// negated; where a key's node names none of the values its fluents may hold, as `false`.
    static func truth(of node: Int, isNegated: Bool) -> TimeConstraint {
        isNegated
            ? TimeConstraint([.difference(from: 0, to: node, most: Bound(0))])
            : TimeConstraint([.difference(from: node, to: 0, most: Bound(0, isStrict: true))])
    }
    
    // MARK: - Private
    /// The choices read in each branch the entity's lines in the branch read in pass through, that one first.
    private func passed(by entity: String) -> [ChoiceTable] {
        var branches = [branch]
        for (read, _) in map.reading(in: branch).readingsOnLines(of: entity) where !branches.contains(read) {
            branches.append(read)
        }
        
        return branches.map(reading)
    }
    
    /// The instants the histories of the branch read in give of knowing.
    private func ownInstants(of knowledge: Knowledge, by entity: String) -> [UnrecordedInstant] {
        if let known = knowings[branch]?[entity]?.first(where: { $0.knowledge == knowledge }) {
            for instant in known.instants {
                log.note(.knowing(entity: entity, knowledge: knowledge, instant: instant), in: branch)
            }
            
            return known.instants
        }
        
        return instants(of: entity) { choice in
            guard case let .knowing(knower, known, instant) = choice else { return nil }
            
            return knower == entity && known == knowledge ? instant : nil
        } making: {
            .knowing(entity: entity, knowledge: knowledge, instant: $0)
        }
    }
    
    /// The instants the histories of the branch read in give of believing.
    private func ownInstants(believing proposition: Proposition, by entity: String) -> [UnrecordedInstant] {
        if let believed = beliefs[branch]?[entity]?.first(where: { $0.proposition == proposition }) {
            for instant in believed.instants {
                log.note(.believing(entity: entity, proposition: proposition, instant: instant), in: branch)
            }
            
            return believed.instants
        }
        
        return instants(of: entity) { choice in
            guard case let .believing(believer, believed, instant) = choice else { return nil }
            
            return believer == entity && believed == proposition ? instant : nil
        } making: {
            .believing(entity: entity, proposition: proposition, instant: $0)
        }
    }
    
    /// The instants of the entity's choices in the branch that `read` takes, for what no record reads, as `make` makes
    /// them where none was made.
    private func instants(
        of entity: String,
        _ read: (Choice) -> UnrecordedInstant?,
        making make: (UnrecordedInstant) -> Choice
    ) -> [UnrecordedInstant] {
        Self.places(of: entity, map: map.reading(in: branch)).map { key in
            let made = log.first { branch, choice -> UnrecordedInstant? in
                guard branch == self.branch, let instant = read(choice), instant.key == key else { return nil }
                
                return instant
            }
            if let made {
                return made
            }
            
            let instant = UnrecordedInstant(in: key, branch: branch, table: table)
            log.add(make(instant), in: branch)
            
            return instant
        }
    }
    
    /// Instants of their own for something the entity may know or believe in the branch `map` reads in.
    private static func instants(of entity: String, map: StageMap, table: PointTable) -> [UnrecordedInstant] {
        places(of: entity, map: map).map { UnrecordedInstant(in: $0, branch: map.branch, table: table) }
    }
    
    /// The stage each unrecorded instant of the entity lies in; `nil` alone where one may lie in any.
    private static func places(of entity: String, map: StageMap) -> [StageKey?] {
        map.hasPartedLines(of: entity) ? map.readings(of: entity) : [nil]
    }
    
    /// The node of a choice the records read in the branch, noted as read there; `nil` where they read none.
    private func noted(_ node: Int?, as choice: (Int) -> Choice) -> Int? {
        guard let node else { return nil }
        
        log.note(choice(node), in: branch)
        
        return node
    }
    
    /// The node of the choice of one node in the branch that `isRead` takes, for what no record reads, as `make` makes
    /// it where none was made.
    private func made(_ isRead: (Choice) -> Bool, making make: () -> Choice) -> Int {
        if let node = log.first({ $0 == branch && isRead($1) ? $1.nodes[0] : nil }) {
            return node
        }
        
        let choice = make()
        log.add(choice, in: branch)
        
        return choice.nodes[0]
    }
    
    /// The nodes of one branch, made from every record over the stages `map` reads there, and the choices of taking
    /// part. A position gets a node only where a record is read in the branch, a presence where one is read in a branch
    /// of its event, as a proposition over a window reads each there is. A `knows` or `believes` without `entity` reads
    /// the choice of every entity but those of `except`, a `tells` or `uses` way that of the entity it is a way of.
    /// `passed` holds, by entity and branch, the branches its lines there pass through.
    private static func read(
        canon: Canon,
        map: StageMap,
        table: PointTable,
        movers: Set<String>,
        participations: inout [String: [StageKey: [CodePointString?: Int]]],
        passed: inout [String: [String?: Set<String?>]]
    ) -> (
        texts: [CodePointString: Int],
        keys: [FluentKey: Int],
        values: [FluentKey: [JSONValue?]],
        positions: [StageKey: [TimePoint: Int]],
        knowings: [String: [(knowledge: Knowledge, instants: [UnrecordedInstant])]],
        beliefs: [String: [(proposition: Proposition, instants: [UnrecordedInstant])]],
        presences: [StageKey: [String: (instant: Int, position: Int)]]
    ) {
        var texts: [CodePointString: Int] = [:]
        var keys: [FluentKey: Int] = [:]
        var values: [FluentKey: [JSONValue?]] = [:]
        var positions: [StageKey: [TimePoint: Int]] = [:]
        var knowings: [String: [(knowledge: Knowledge, instants: [UnrecordedInstant])]] = [:]
        var beliefs: [String: [(proposition: Proposition, instants: [UnrecordedInstant])]] = [:]
        var presences: [StageKey: [String: (instant: Int, position: Int)]] = [:]
        let entities = canon.records.filter { $0.entity != nil }.map(\.id)
        func noteFluent(_ fluent: Fluent) {
            let key = fluent.key
            if keys[key] == nil {
                keys[key] = table.makeNode()
            }
            if !(values[key] ?? key.values).contains(fluent.value) {
                values[key, default: key.values].append(fluent.value)
            }
        }
        func noteKnowing(entity: String, knowledge: Knowledge) {
            if !(knowings[entity] ?? []).contains(where: { $0.knowledge == knowledge }) {
                let instants = instants(of: entity, map: map, table: table)
                knowings[entity, default: []].append((knowledge: knowledge, instants: instants))
            }
        }
        func noteBelief(entity: String, proposition: Proposition) {
            if !(beliefs[entity] ?? []).contains(where: { $0.proposition == proposition }) {
                let instants = instants(of: entity, map: map, table: table)
                beliefs[entity, default: []].append((proposition: proposition, instants: instants))
            }
        }
        // Each stage of the entity read in the branch, and the one `stage` names, taking part, and in `role` where one
        // is given, where the event has `others` and no participant entry of the entity, and holds in the branch and in
        // one of `read`: read in any branch the event holds in, taking part asks where the stage was in each.
        func noteParticipation(
            entity: String,
            stage: String?,
            event id: String,
            role: CodePointString?,
            in read: Set<String?>
        ) {
            guard
                let event = canon.record(id)?.event,
                event.holds(in: map.branch),
                read.contains(where: event.holds(in:)),
                event.hasOthers,
                !(event.participants ?? []).contains(where: { $0.entity == entity })
            else {
                return
            }
            
            var stages = map.stages(meant: entity, stage: nil, at: nil)
            if let stage, !stages.contains(StageKey(entity: entity, start: stage)) {
                stages.append(StageKey(entity: entity, start: stage))
            }
            for key in stages {
                for named in [nil, role] where participations[id]?[key]?[named] == nil {
                    participations[id, default: [:]][key, default: [:]][named] = table.makeNode()
                }
                if presences[key]?[id] == nil {
                    presences[key, default: [:]][id] = (instant: table.makeNode(), position: table.makeNode())
                }
            }
        }
        // The branches of `read`, and those the lines there of one of the entities pass through, as what one knows may
        // have come to be known in any of them.
        func branches(_ read: Set<String?>, passedBy knowers: [String]) -> Set<String?> {
            guard read.count < map.branches.count else { return read }
            
            return knowers.reduce(into: read) { branches, knower in
                for branch in read {
                    let known = passed[knower]?[branch]
                        ?? Set(map.reading(in: branch).readingsOnLines(of: knower).map(\.branch))
                    passed[knower, default: [:]][branch] = known
                    branches.formUnion(known)
                }
            }
        }
        // Reads a proposition that is read in each branch of `read`.
        func noteProposition(_ proposition: Proposition, in read: Set<String?>) {
            switch proposition {
            case let .text(text, nil):
                if texts[text] == nil {
                    texts[text] = table.makeNode()
                }
                
            case let .fluent(fluent, _, _):
                noteFluent(fluent)
                
            case let .did(.some(entity), stage, event, role):
                noteParticipation(entity: entity, stage: stage, event: event, role: role, in: read)
                
            case let .located(entity, stage, _, .anchor(anchor)) where read.contains(map.branch):
                let point = TimePoint.event(anchor.event, anchor.point == .start ? .start : .end)
                for key in map.stages(meant: entity, stage: stage, at: nil) where positions[key]?[point] == nil {
                    positions[key, default: [:]][point] = table.makeNode()
                }
                for mover in movers.sorted(by: { $0.utf8.lexicographicallyPrecedes($1.utf8) }) {
                    for key in map.stages(meant: mover, stage: nil, at: nil) where positions[key]?[point] == nil {
                        positions[key, default: [:]][point] = table.makeNode()
                    }
                }
                
            case let .knows(entity, _, knowledge, _, except):
                let knowers = entity.map { [$0] } ?? entities.filter { !(except ?? []).contains($0) }
                for knower in knowers {
                    noteKnowing(entity: knower, knowledge: knowledge)
                    if case let .proposition(.did(_, _, event, _)) = knowledge {
                        noteKnowing(entity: knower, knowledge: .event(event))
                    }
                }
                if case let .proposition(inner) = knowledge {
                    noteProposition(inner, in: branches(read, passedBy: knowers))
                }
                
            case let .believes(entity, _, that, _, except):
                let believers = entity.map { [$0] } ?? entities.filter { !(except ?? []).contains($0) }
                for believer in believers {
                    noteBelief(entity: believer, proposition: that)
                }
                
            case let .not(inner):
                noteProposition(inner, in: read)
                
            case let .holdsIn(named, inner):
                noteProposition(inner, in: [named])
                
            default:
                break
            }
        }
        for record in canon.records {
            let read = Set(map.branches.filter(record.holds(in:)))
            if let statement = record.statement {
                noteProposition(statement.holds, in: read)
            }
            for use in record.event?.uses ?? [] {
                noteKnowing(entity: use.entity, knowledge: use.knowledge)
                if case let .proposition(proposition) = use.knowledge {
                    noteProposition(proposition, in: branches(read, passedBy: [use.entity]))
                }
            }
            for effect in record.event?.effects ?? [] {
                if let change = effect.change {
                    noteFluent(change.fluent)
                }
                switch effect {
                case let .learns(_, _, .event(event), from, _, _, _):
                    if let from {
                        noteKnowing(entity: from.entity, knowledge: .event(event))
                    }
                    
                case let .learns(_, _, .proposition(proposition), from, _, _, _):
                    noteProposition(proposition, in: branches(read, passedBy: from.map { [$0.entity] } ?? []))
                    if let from {
                        noteKnowing(entity: from.entity, knowledge: .proposition(proposition))
                    }
                    
                default:
                    break
                }
            }
        }
        
        return (
            texts: texts,
            keys: keys,
            values: values,
            positions: positions,
            knowings: knowings,
            beliefs: beliefs,
            presences: presences
        )
    }
}
