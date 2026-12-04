//
//  ChoiceTable.swift
//  Akasha
//

// The finite choices a history makes that more than one record may read (AKASHA-2, Truth): the value of each `text`
// proposition without `truth`, one for every such proposition with the same string, and each fluent's value before
// its first change. Each is one node, whose distance after node 0 names the choice, so every constraint that reads
// a choice reads the same one and its negation is that of its difference bounds:
//
// - a truth value is `true` where the node lies after node 0, and `false` where it does not;
// - the value of an entity's attribute key is the i-th value the records give that key, from 1, where the node lies
//   after i - 1 and at most i, the last one unbounded above, and none of them where it lies at most 0.
//
// The nodes are made once, from every record, so dropping a record drops what it reads of a choice, not the choice.
// A string, key or relation that no record names gets a node of its own each time it is read. So does every one in
// a world with branches, where a history fixes each choice in each branch (AKASHA-2, Truth), and two reads in two
// branches may differ.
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
    
    // MARK: - Initializer
    init(canon: Canon, table: PointTable) {
        self.table = table
        guard canon.branches.isEmpty else {
            self.texts = [:]
            self.attributes = [:]
            self.values = [:]
            self.relations = [:]
            return
        }
        
        var texts: [[UInt8]: Int] = [:]
        var attributes: [String: [String: Int]] = [:]
        var values: [String: [String: [JSONValue]]] = [:]
        var relations: [String: [String: [String: Int]]] = [:]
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
            for effect in record.event?.effects ?? [] {
                switch effect {
                case let .attribute(entity, _, key, value):
                    noteAttribute(entity: entity, key: key, value: value)
                    
                case let .relation(entity, _, relation, counterpart, _):
                    noteRelation(entity: entity, relation: relation, counterpart: counterpart)
                    
                default:
                    break
                }
            }
        }
        
        self.texts = texts
        self.attributes = attributes
        self.values = values
        self.relations = relations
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
    
    // MARK: - Private
    private func truth(of node: Int, isNegated: Bool) -> TimeConstraint {
        isNegated
            ? TimeConstraint([.difference(from: 0, to: node, most: Bound(0))])
            : TimeConstraint([.difference(from: node, to: 0, most: Bound(0, isStrict: true))])
    }
}
