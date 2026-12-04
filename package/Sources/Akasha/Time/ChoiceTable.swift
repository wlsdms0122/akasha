//
//  ChoiceTable.swift
//  Akasha
//

// The finite choices a history makes that more than one record may read (AKASHA-2, Truth): the value of each `text`
// proposition without `truth`, one for every such proposition with the same string, each fluent's value before its
// first change, each stage's position at the point of each anchor a `located` statement is read at, and, for each
// entity and what it knows or believes, the instant before its first change of knowing or believing at which it came
// to know or believe through no recorded way, or none (AKASHA-4, Knowledge in one history; AKASHA-2, Claims). Each is
// one node, whose distance after node 0 names the choice, so every constraint that reads a choice reads the same one
// and its negation is that of its difference bounds:
//
// - a truth value is `true` where the node lies after node 0, and `false` where it does not, as whether there is an
//   instant of coming to know or believe is;
// - the instant of coming to know or believe is a node of its own, read only where there is one;
// - the value of an entity's attribute key is the i-th value the records give that key, from 1, where the node lies
//   after i - 1 and at most i, the last one unbounded above, and none of them where it lies at most 0;
// - a position is the place numbered i (`PlaceContainment`) where the node lies after i - 1 and at most i, and
//   somewhere no record names where it lies at most 0 or after the last number.
//
// The nodes are made once, from every record, so dropping a record drops what it reads of a choice, not the choice.
// A `knows` or `believes` without `entity` reads the choice of every entity but those of `except`, and a `tells` or
// `uses` way that of the entity it is a way of. A string, key, relation, position, knowing or believing that no record
// reads gets nodes of its own each time it is read. So does
// every one in a world with branches, where a history fixes each choice in each branch (AKASHA-2, Truth), and two
// reads in two branches may differ.
struct ChoiceTable {
    // MARK: - Property
    private let table: PointTable
    // By the UTF-8 of the string, as JSON strings are equal by their code points.
    private let texts: [[UInt8]: Int]
    // By entity and key: the node and the values the records give the key, in the order the records give them.
    private let attributes: [String: [String: Int]]
    private let values: [String: [String: [JSONValue]]]
    // By `a`, relation and `b`.
    private let relations: [String: [String: [String: Int]]]
    // By stage and the anchor's point.
    private let positions: [StageKey: [TimePoint: Int]]
    // By entity, then what is known in the order the records name it: the instant's node and the truth's.
    private let knowings: [String: [(knowledge: Knowledge, node: Int, truth: Int)]]
    // By entity, then what is believed in the order the records name it: the instant's node and the truth's.
    private let beliefs: [String: [(proposition: Proposition, node: Int, truth: Int)]]
    
    // MARK: - Initializer
    init(canon: Canon, map: StageMap, table: PointTable) {
        self.table = table
        guard canon.branches.isEmpty else {
            self.texts = [:]
            self.attributes = [:]
            self.values = [:]
            self.relations = [:]
            self.positions = [:]
            self.knowings = [:]
            self.beliefs = [:]
            return
        }
        
        var texts: [[UInt8]: Int] = [:]
        var attributes: [String: [String: Int]] = [:]
        var values: [String: [String: [JSONValue]]] = [:]
        var relations: [String: [String: [String: Int]]] = [:]
        var positions: [StageKey: [TimePoint: Int]] = [:]
        var knowings: [String: [(knowledge: Knowledge, node: Int, truth: Int)]] = [:]
        var beliefs: [String: [(proposition: Proposition, node: Int, truth: Int)]] = [:]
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
                
            case let .located(entity, stage, _, .anchor(anchor)):
                let point = TimePoint.event(anchor.event, anchor.point == .start ? .start : .end)
                for key in map.stages(meant: entity, stage: stage, at: nil) where positions[key]?[point] == nil {
                    positions[key, default: [:]][point] = table.makeNode()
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
                    
                case let .learns(_, _, .event(event), from, _):
                    if let from {
                        noteKnowing(entity: from.entity, knowledge: .event(event))
                    }
                    
                case let .learns(_, _, .proposition(proposition), from, _):
                    noteProposition(proposition)
                    if let from {
                        noteKnowing(entity: from.entity, knowledge: .proposition(proposition))
                    }
                    
                default:
                    break
                }
            }
        }
        
        self.texts = texts
        self.attributes = attributes
        self.values = values
        self.relations = relations
        self.positions = positions
        self.knowings = knowings
        self.beliefs = beliefs
    }
    
    // MARK: - Public
    // Where the `text` proposition without `truth` holds, or where it does not.
    func text(_ text: String, isNegated: Bool) -> TimeConstraint {
        truth(of: texts[Array(text.utf8)] ?? table.makeNode(), isNegated: isNegated)
    }
    
    // Where the fluent holds before its first change, or where it does not; `nil` where that is no set of
    // alternatives here, as for a value the records never give.
    func initial(_ fluent: Fluent, isNegated: Bool) -> TimeConstraint? {
        switch fluent {
        case let .attribute(entity, key, value):
            let node = attributes[entity]?[key] ?? table.makeNode()
            let given = values[entity]?[key] ?? []
            guard let index = given.firstIndex(of: value) else {
                // Another value lies where none the records give does, among other choices.
                return isNegated ? nil : TimeConstraint([.difference(from: 0, to: node, most: Bound(0))])
            }
            
            var atoms: [TimeAtom] = [.difference(from: node, to: 0, most: Bound(-index, isStrict: true))]
            if index + 1 < given.count {
                atoms.append(.difference(from: 0, to: node, most: Bound(index + 1)))
            }
            let holding = TimeConstraint(atoms)
            
            return isNegated ? holding.negation() : holding
            
        case let .relation(entity, relation, counterpart):
            let node = relations[entity]?[relation]?[counterpart] ?? table.makeNode()
            
            return truth(of: node, isNegated: isNegated)
        }
    }
    
    // Where the position of the stage at `point`, an anchor's point or `nil` for a node of its own, is one of the
    // places numbered `run`, or where it is not.
    func position(
        of stage: StageKey,
        at point: TimePoint?,
        in run: ClosedRange<Int>,
        isNegated: Bool
    ) -> TimeConstraint {
        let node = point.flatMap { positions[stage]?[$0] } ?? table.makeNode()
        let holding = TimeConstraint([
            .difference(from: node, to: 0, most: Bound(1 - run.lowerBound, isStrict: true)),
            .difference(from: 0, to: node, most: Bound(run.upperBound))
        ])
        
        return isNegated ? holding.negation() ?? .always : holding
    }
    
    // The nodes of the instant at which the entity came to know through no recorded way, and of whether there is one.
    func instant(of knowledge: Knowledge, by entity: String) -> (node: Int, truth: Int) {
        guard let known = knowings[entity]?.first(where: { $0.knowledge == knowledge }) else {
            return (node: table.makeNode(), truth: table.makeNode())
        }
        
        return (node: known.node, truth: known.truth)
    }
    
    // The nodes of the instant at which the entity came to believe the proposition through no recorded way, and of
    // whether there is one.
    func instant(believing proposition: Proposition, by entity: String) -> (node: Int, truth: Int) {
        guard let believed = beliefs[entity]?.first(where: { $0.proposition == proposition }) else {
            return (node: table.makeNode(), truth: table.makeNode())
        }
        
        return (node: believed.node, truth: believed.truth)
    }
    
    // Where the truth value the node names is `true`, or where it is `false` when negated.
    func truth(of node: Int, isNegated: Bool) -> TimeConstraint {
        isNegated
            ? TimeConstraint([.difference(from: 0, to: node, most: Bound(0))])
            : TimeConstraint([.difference(from: node, to: 0, most: Bound(0, isStrict: true))])
    }
    
    // MARK: - Private
}
