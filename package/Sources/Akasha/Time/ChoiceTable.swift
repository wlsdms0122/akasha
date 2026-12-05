//
//  ChoiceTable.swift
//  Akasha
//

/// The finite choices a history makes that more than one record may read (AKASHA-2, Truth): the value of each `text`
/// proposition without `truth`, one for every such proposition with the same string, each fluent's value before its
/// first change, each stage's position at the point of each anchor a `located` statement is read at, and, for each
/// entity and what it knows or believes, the instant before its first change of knowing or believing at which it came
/// to know or believe through no recorded way, or none (AKASHA-4, Knowledge in one history; AKASHA-2, Claims), and, for
/// each event with `others` and each stage of an entity none of its participant entries has, whether the stage took
/// part in it, and in each role, with an instant of the event at which it was there where it did and its position then
/// (AKASHA-2, Truth). Each is one node, whose distance after node 0 names the choice, so every constraint that reads a
/// choice reads the same one and its negation is that of its difference bounds:
///
/// - a truth value is `true` where the node lies after node 0, and `false` where it does not, as whether there is an
///   instant of coming to know or believe is, and whether a stage took part, or took part in a role;
/// - the instant of coming to know or believe, and the instant at which a stage was there, is a node of its own, read
///   only where there is one;
/// - the value of an entity's attribute key is the i-th value the records give that key, from 1, where the node lies
///   after i - 1 and at most i, the last one unbounded above, and none of them where it lies at most 0;
/// - a position is the place numbered i (`PlaceContainment`) where the node lies after i - 1 and at most i, and
///   somewhere no record names where it lies at most 0 or after the last number.
///
/// A history fixes each choice in each branch (AKASHA-2, Truth), so every node is made once for each branch, from
/// every record, and a table reads in `branch` as `StageMap` does; a world without branches is the one branch `nil`.
/// Dropping a record drops what it reads of a choice, not the choice. A `knows` or `believes` without `entity` reads
/// the choice of every entity but those of `except`, and a `tells` or `uses` way that of the entity it is a way of. A
/// string, key, relation, position, knowing, believing or taking part that no record reads gets nodes of its own each
/// time it is read, which `noting(_:)` gives.
struct ChoiceTable {
    // MARK: - Property
    private(set) var branch: String?
    private let table: PointTable
    /// By branch, then by the UTF-8 of the string, as JSON strings are equal by their code points.
    private let texts: [String?: [[UInt8]: Int]]
    /// By branch, entity and key, the node; by entity and key, the values the records give the key, in the order the
    /// records give them.
    private let attributes: [String?: [String: [String: Int]]]
    private let values: [String: [String: [JSONValue]]]
    /// By branch, `a`, relation and `b`.
    private let relations: [String?: [String: [String: [String: Int]]]]
    /// By branch, stage and the anchor's point.
    private let positions: [String?: [StageKey: [TimePoint: Int]]]
    /// By branch and entity, then what is known in the order the records name it: the instant's node and the truth's.
    private let knowings: [String?: [String: [(knowledge: Knowledge, node: Int, truth: Int)]]]
    /// By branch and entity, then what is believed in the order the records name it: the instant's node and the
    /// truth's.
    private let beliefs: [String?: [String: [(proposition: Proposition, node: Int, truth: Int)]]]
    /// By event, stage and role, whether the stage took part, in the role where one is given: one choice in every
    /// branch the event holds in, whose participants are the same in each (AKASHA-9, What holds in a branch).
    private let participations: [String: [StageKey: [String?: Int]]]
    /// By branch, stage and event, an instant at which the stage took part and its position then.
    private let presences: [String?: [StageKey: [String: (instant: Int, position: Int)]]]
    /// The choices made for what no record reads, while a reader notes them.
    private let log = ChoiceLog()
    
    /// The choices the records read in `branch`, each once.
    var choices: [Choice] {
        var choices: [Choice] = []
        for (text, node) in texts[branch] ?? [:] {
            choices.append(.text(String(decoding: text, as: UTF8.self), truth: node))
        }
        for (entity, keys) in attributes[branch] ?? [:] {
            for (key, node) in keys {
                choices.append(.attribute(entity: entity, key: key, values: values[entity]?[key] ?? [], node: node))
            }
        }
        for (entity, relations) in relations[branch] ?? [:] {
            for (relation, counterparts) in relations {
                for (counterpart, node) in counterparts {
                    choices.append(.relation(entity: entity, relation: relation, counterpart: counterpart, truth: node))
                }
            }
        }
        for (key, points) in positions[branch] ?? [:] {
            choices += points.map { .position(key, at: $0.key, node: $0.value) }
        }
        for (entity, known) in knowings[branch] ?? [:] {
            choices += known.map {
                .knowing(entity: entity, knowledge: $0.knowledge, instant: $0.node, truth: $0.truth)
            }
        }
        for (entity, believed) in beliefs[branch] ?? [:] {
            choices += believed.map {
                .believing(entity: entity, proposition: $0.proposition, instant: $0.node, truth: $0.truth)
            }
        }
        for (event, stages) in participations {
            for (key, roles) in stages where presences[branch]?[key]?[event] != nil {
                choices += roles.map { .participation(key, event: event, role: $0.key, truth: $0.value) }
            }
        }
        for (key, events) in presences[branch] ?? [:] {
            choices += events.map {
                .presence(key, event: $0.key, instant: $0.value.instant, position: $0.value.position)
            }
        }
        
        return choices
    }
    
    // MARK: - Initializer
    /// `movers` are the places a `location` effect moves (`PlaceContainment.free`): their positions are read at every
    /// anchor a `located` statement is read at, as what contains a place there may go with them.
    init(canon: Canon, map: StageMap, table: PointTable, movers: Set<String> = []) {
        var texts: [String?: [[UInt8]: Int]] = [:]
        var attributes: [String?: [String: [String: Int]]] = [:]
        var values: [String: [String: [JSONValue]]] = [:]
        var relations: [String?: [String: [String: [String: Int]]]] = [:]
        var positions: [String?: [StageKey: [TimePoint: Int]]] = [:]
        var knowings: [String?: [String: [(knowledge: Knowledge, node: Int, truth: Int)]]] = [:]
        var beliefs: [String?: [String: [(proposition: Proposition, node: Int, truth: Int)]]] = [:]
        var participations: [String: [StageKey: [String?: Int]]] = [:]
        var presences: [String?: [StageKey: [String: (instant: Int, position: Int)]]] = [:]
        for branch in map.branches {
            let read = Self.read(
                canon: canon,
                map: map.reading(in: branch),
                table: table,
                movers: movers,
                participations: &participations
            )
            texts[branch] = read.texts
            attributes[branch] = read.attributes
            values = read.values
            relations[branch] = read.relations
            positions[branch] = read.positions
            knowings[branch] = read.knowings
            beliefs[branch] = read.beliefs
            presences[branch] = read.presences
        }
        
        self.branch = map.branches[0]
        self.table = table
        self.texts = texts
        self.attributes = attributes
        self.values = values
        self.relations = relations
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
    
    /// What `read` gives, and the choices made while it reads for what no record reads, in the order made.
    func noting<Result>(_ read: () -> Result) -> (result: Result, made: [Choice]) {
        log.noting(read)
    }
    
    /// Where the `text` proposition without `truth` holds, or where it does not.
    func text(_ text: String, isNegated: Bool) -> TimeConstraint {
        guard let node = texts[branch]?[Array(text.utf8)] else {
            let node = table.makeNode()
            log.note(.text(text, truth: node))
            
            return truth(of: node, isNegated: isNegated)
        }
        
        return truth(of: node, isNegated: isNegated)
    }
    
    /// Where the fluent holds before its first change, or where it does not.
    func initial(_ fluent: Fluent, isNegated: Bool) -> TimeConstraint {
        switch fluent {
        case let .attribute(entity, key, value):
            let given = values[entity]?[key] ?? []
            let node = attributes[branch]?[entity]?[key]
                ?? made(.attribute(entity: entity, key: key, values: given, node: table.makeNode()))
            guard let index = given.firstIndex(of: value) else {
                // Another value lies where none the records give does, among other choices, and may be this one or not,
                // so the negation holds in every placement.
                return isNegated ? .always : TimeConstraint([.difference(from: 0, to: node, most: Bound(0))])
            }
            
            let holding = Self.value(node, at: index, of: given.count)
            
            return isNegated ? holding.negation() : holding
            
        case let .relation(entity, relation, counterpart):
            let node = relations[branch]?[entity]?[relation]?[counterpart]
                ?? made(.relation(
                    entity: entity,
                    relation: relation,
                    counterpart: counterpart,
                    truth: table.makeNode()
                ))
            
            return truth(of: node, isNegated: isNegated)
        }
    }
    
    /// Where an attribute's node names the value at `index` of the `count` values the records give its key.
    static func value(_ node: Int, at index: Int, of count: Int) -> TimeConstraint {
        var atoms: [TimeAtom] = [.difference(from: node, to: 0, most: Bound(-index, isStrict: true))]
        if index + 1 < count {
            atoms.append(.difference(from: 0, to: node, most: Bound(index + 1)))
        }
        
        return TimeConstraint(atoms)
    }
    
    /// The anchors' points at which a `located` reads the stage's position, in the order of their nodes.
    func anchors(of stage: StageKey) -> [TimePoint] {
        (positions[branch]?[stage] ?? [:]).sorted { $0.value < $1.value }.map(\.key)
    }
    
    /// The node of the stage's position at `point`, an anchor's point or `nil` for a node of its own.
    func position(of stage: StageKey, at point: TimePoint?) -> Int {
        if let node = point.flatMap({ positions[branch]?[stage]?[$0] }) {
            return node
        }
        guard let point else { return table.makeNode() }
        
        return made(.position(stage, at: point, node: table.makeNode()))
    }
    
    /// Where the position the node names is one of the places numbered `run`, or where it is not.
    func position(_ node: Int, in run: ClosedRange<Int>, isNegated: Bool) -> TimeConstraint {
        Self.position(node, in: run, isNegated: isNegated)
    }
    
    static func position(_ node: Int, in run: ClosedRange<Int>, isNegated: Bool) -> TimeConstraint {
        let holding = TimeConstraint([
            .difference(from: node, to: 0, most: Bound(1 - run.lowerBound, isStrict: true)),
            .difference(from: 0, to: node, most: Bound(run.upperBound))
        ])
        
        return isNegated ? holding.negation() : holding
    }
    
    /// The nodes of the instant at which the entity came to know through no recorded way, and of whether there is one.
    func instant(of knowledge: Knowledge, by entity: String) -> (node: Int, truth: Int) {
        guard let known = knowings[branch]?[entity]?.first(where: { $0.knowledge == knowledge }) else {
            let (node, truth) = (table.makeNode(), table.makeNode())
            log.note(.knowing(entity: entity, knowledge: knowledge, instant: node, truth: truth))
            
            return (node: node, truth: truth)
        }
        
        return (node: known.node, truth: known.truth)
    }
    
    /// The nodes of the instant at which the entity came to believe the proposition through no recorded way, and of
    /// whether there is one.
    func instant(believing proposition: Proposition, by entity: String) -> (node: Int, truth: Int) {
        guard let believed = beliefs[branch]?[entity]?.first(where: { $0.proposition == proposition }) else {
            let (node, truth) = (table.makeNode(), table.makeNode())
            log.note(.believing(entity: entity, proposition: proposition, instant: node, truth: truth))
            
            return (node: node, truth: truth)
        }
        
        return (node: believed.node, truth: believed.truth)
    }
    
    /// The node of whether the stage took part in the event, in `role` where one is given, as one none of the event's
    /// participant entries has.
    func participation(of stage: StageKey, at event: String, role: String?) -> Int {
        participations[event]?[stage]?[role]
            ?? made(.participation(stage, event: event, role: role, truth: table.makeNode()))
    }
    
    /// The nodes of an instant of the event at which the stage, where it took part, was there, and of its position
    /// then.
    func presence(of stage: StageKey, at event: String) -> (instant: Int, position: Int) {
        if let presence = presences[branch]?[stage]?[event] {
            return presence
        }
        
        let (instant, position) = (table.makeNode(), table.makeNode())
        log.note(.presence(stage, event: event, instant: instant, position: position))
        
        return (instant: instant, position: position)
    }
    
    /// The nodes of each instant at which the stage took part in an event, where it did, and of its position then, in
    /// ascending code point order of the events' ids.
    func presences(of stage: StageKey) -> [(instant: Int, position: Int)] {
        (presences[branch]?[stage] ?? [:])
            .sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
            .map(\.value)
    }
    
    /// Where the truth value the node names is `true`, or where it is `false` when negated.
    func truth(of node: Int, isNegated: Bool) -> TimeConstraint {
        Self.truth(of: node, isNegated: isNegated)
    }
    
    /// Where the truth value the node names is `true`, or where it is `false` when negated; where an attribute's node
    /// names none of the values the records give, as `false`.
    static func truth(of node: Int, isNegated: Bool) -> TimeConstraint {
        isNegated
            ? TimeConstraint([.difference(from: 0, to: node, most: Bound(0))])
            : TimeConstraint([.difference(from: node, to: 0, most: Bound(0, isStrict: true))])
    }
    
    // MARK: - Private
    /// The node of a choice made of one node for what no record reads, noted in the log.
    private func made(_ choice: Choice) -> Int {
        log.note(choice)
        
        return choice.nodes[0]
    }
    
    /// The nodes of one branch, made from every record over the stages `map` reads in that branch, and the choices of
    /// taking part, which every branch shares.
    private static func read(
        canon: Canon,
        map: StageMap,
        table: PointTable,
        movers: Set<String>,
        participations: inout [String: [StageKey: [String?: Int]]]
    ) -> (
        texts: [[UInt8]: Int],
        attributes: [String: [String: Int]],
        values: [String: [String: [JSONValue]]],
        relations: [String: [String: [String: Int]]],
        positions: [StageKey: [TimePoint: Int]],
        knowings: [String: [(knowledge: Knowledge, node: Int, truth: Int)]],
        beliefs: [String: [(proposition: Proposition, node: Int, truth: Int)]],
        presences: [StageKey: [String: (instant: Int, position: Int)]]
    ) {
        var texts: [[UInt8]: Int] = [:]
        var attributes: [String: [String: Int]] = [:]
        var values: [String: [String: [JSONValue]]] = [:]
        var relations: [String: [String: [String: Int]]] = [:]
        var positions: [StageKey: [TimePoint: Int]] = [:]
        var knowings: [String: [(knowledge: Knowledge, node: Int, truth: Int)]] = [:]
        var beliefs: [String: [(proposition: Proposition, node: Int, truth: Int)]] = [:]
        var presences: [StageKey: [String: (instant: Int, position: Int)]] = [:]
        let entities = canon.records.filter { $0.entity != nil }.map(\.id)
        func noteAttribute(entity: String, key: String, value: JSONValue) {
            if attributes[entity]?[key] == nil {
                attributes[entity, default: [:]][key] = table.makeNode()
            }
            if !(values[entity]?[key] ?? []).contains(value) {
                values[entity, default: [:]][key, default: []].append(value)
            }
        }
        func noteRelation(entity: String, relation: String, counterpart: String) {
            if relations[entity]?[relation]?[counterpart] == nil {
                relations[entity, default: [:]][relation, default: [:]][counterpart] = table.makeNode()
            }
        }
        func noteKnowing(entity: String, knowledge: Knowledge) {
            if !(knowings[entity] ?? []).contains(where: { $0.knowledge == knowledge }) {
                let instant = (knowledge: knowledge, node: table.makeNode(), truth: table.makeNode())
                knowings[entity, default: []].append(instant)
            }
        }
        func noteBelief(entity: String, proposition: Proposition) {
            if !(beliefs[entity] ?? []).contains(where: { $0.proposition == proposition }) {
                let instant = (proposition: proposition, node: table.makeNode(), truth: table.makeNode())
                beliefs[entity, default: []].append(instant)
            }
        }
        // Each stage of the entity read in the branch, and the one `stage` names, taking part, and in `role` where one
        // is given, where the event has `others` and no participant entry of the entity.
        func noteParticipation(entity: String, stage: String?, event id: String, role: String?) {
            guard
                let event = canon.record(id)?.event,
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
        func noteProposition(_ proposition: Proposition) {
            switch proposition {
            case let .text(text, nil):
                if texts[Array(text.utf8)] == nil {
                    texts[Array(text.utf8)] = table.makeNode()
                }
                
            case let .fluent(.attribute(entity, key, value), _, _):
                noteAttribute(entity: entity, key: key, value: value)
                
            case let .fluent(.relation(entity, relation, counterpart), _, _):
                noteRelation(entity: entity, relation: relation, counterpart: counterpart)
                
            case let .did(.some(entity), stage, event, role):
                noteParticipation(entity: entity, stage: stage, event: event, role: role)
                
            case let .located(entity, stage, _, .anchor(anchor)):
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
                    noteProposition(inner)
                }
                
            case let .believes(entity, _, that, _, except):
                let believers = entity.map { [$0] } ?? entities.filter { !(except ?? []).contains($0) }
                for believer in believers {
                    noteBelief(entity: believer, proposition: that)
                }
                
            case let .not(inner), let .holdsIn(_, inner):
                noteProposition(inner)
                
            default:
                break
            }
        }
        for record in canon.records {
            if let statement = record.statement {
                noteProposition(statement.holds)
            }
            for use in record.event?.uses ?? [] {
                noteKnowing(entity: use.entity, knowledge: use.knowledge)
                if case let .proposition(proposition) = use.knowledge {
                    noteProposition(proposition)
                }
            }
            for effect in record.event?.effects ?? [] {
                switch effect {
                case let .attribute(entity, _, key, value):
                    noteAttribute(entity: entity, key: key, value: value)
                    
                case let .relation(entity, _, relation, counterpart, _):
                    noteRelation(entity: entity, relation: relation, counterpart: counterpart)
                    
                case let .learns(_, _, .event(event), from, _, _):
                    if let from {
                        noteKnowing(entity: from.entity, knowledge: .event(event))
                    }
                    
                case let .learns(_, _, .proposition(proposition), from, _, _):
                    noteProposition(proposition)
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
            attributes: attributes,
            values: values,
            relations: relations,
            positions: positions,
            knowings: knowings,
            beliefs: beliefs,
            presences: presences
        )
    }
}
