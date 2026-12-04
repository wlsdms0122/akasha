//
//  FluentTopicReader.swift
//  Akasha
//

// Gathers, from the records of one world that hold in one branch, what an impact's `fluent` reads of each entity
// (AKASHA-1, Acceptance): every fluent naming it that a record starts or stops by name or holds in a proposition
// (AKASHA-5, Fluents), each event and proposition it has a way or a stop of knowing or that a `knows` proposition of it
// holds (AKASHA-4, Ways of knowing), and each proposition a `believes` effect of it holds as its claim or a `believes`
// proposition of it holds (AKASHA-2, Claims).
//
// A topic is left out where it names a record that the world, or the other world compared with it, does not hold as
// its reference requires: an event only one of the two worlds holds, and an entity or a stage either cannot read.
struct FluentTopicReader {
    // MARK: - Property
    private let world: WorldHistory
    // The world compared with it.
    private let other: Canon
    
    // MARK: - Initializer
    init(world: WorldHistory, other: Canon) {
        self.world = world
        self.other = other
    }
    
    // MARK: - Public
    // By entity, each topic once, in the order the records give them; a `public` event is a topic of every entity.
    func topics(in branch: String?) -> [String: [FluentTopic]] {
        var gathered: [String: [FluentTopic]] = [:]
        var publicEvents: [String] = []
        for record in world.canon.records {
            if let entity = record.entity {
                gather(entity, id: record.id, into: &gathered)
            }
            if let statement = record.statement, statement.holds(in: branch) {
                gather(statement.holds, written: record.object["holds"], into: &gathered)
            }
            guard let event = record.event, event.holds(in: branch) else { continue }
            
            if event.isPublic {
                publicEvents.append(record.id)
            }
            for participant in event.participants ?? [] where participant.knows {
                add(.event(record.id), of: participant.entity, into: &gathered)
            }
            for (index, use) in (event.uses ?? []).enumerated() {
                let written = element(index, of: "uses", in: record)?["that"]
                gather(use.knowledge, written: written, of: use.entity, into: &gathered)
            }
            for (index, effect) in (event.effects ?? []).enumerated() {
                gather(effect, written: element(index, of: "effects", in: record), branch: branch, into: &gathered)
            }
        }
        var topics: [String: [FluentTopic]] = [:]
        for record in world.canon.records where record.entity != nil {
            let own = gathered[record.id] ?? []
            let known = publicEvents.map { FluentTopic.event($0) }.filter { !own.contains($0) }
            topics[record.id] = (own + known).filter { isHeld($0) }
        }
        
        return topics
    }
    
    // MARK: - Private
    private func add(_ topic: FluentTopic, of entity: String, into gathered: inout [String: [FluentTopic]]) {
        guard !(gathered[entity] ?? []).contains(topic) else { return }
        
        gathered[entity, default: []].append(topic)
    }
    
    // A fluent is a topic of each entity it names: an attribute's `entity`, a relation's `a` and `b`.
    private func add(_ fluent: Fluent, into gathered: inout [String: [FluentTopic]]) {
        add(.fluent(fluent), of: fluent.entity, into: &gathered)
        if case let .relation(_, _, counterpart) = fluent {
            add(.fluent(fluent), of: counterpart, into: &gathered)
        }
    }
    
    // The value at `path` of nested objects.
    private func member(_ path: [String], of object: JSONObject) -> JSONValue? {
        var value: JSONValue? = .object(object)
        for name in path {
            guard case let .object(inner) = value else { return nil }
            
            value = inner[name]
        }
        
        return value
    }
    
    // An entity's `attributes` and `relations`, which start their fluents before every point of world time.
    private func gather(_ entity: Entity, id: String, into gathered: inout [String: [FluentTopic]]) {
        for attribute in entity.attributes?.members ?? [] {
            add(.attribute(entity: id, key: attribute.name, value: attribute.value), into: &gathered)
        }
        for relation in entity.relations ?? [] {
            let fluent = Fluent.relation(entity: id, relation: relation.relation, counterpart: relation.counterpart)
            add(fluent, into: &gathered)
        }
    }
    
    // An effect's own fluent, the knowing of a `learns` effect's learner and of whoever its `from` names, and the
    // believing of a `believes` effect; the propositions it holds are gathered too.
    private func gather(
        _ effect: Effect,
        written: JSONObject?,
        branch: String?,
        into gathered: inout [String: [FluentTopic]]
    ) {
        switch effect {
        case let .attribute(entity, _, key, value):
            add(.attribute(entity: entity, key: key, value: value), into: &gathered)
            
        case let .relation(entity, _, relation, counterpart, _):
            add(.relation(entity: entity, relation: relation, counterpart: counterpart), into: &gathered)
            
        case let .learns(entity, _, learning, from, ends):
            let learners = [entity] + (from.map { [$0.entity] } ?? [])
            switch learning {
            case let .event(event):
                learners.forEach { add(.event(event), of: $0, into: &gathered) }
                
            case let .selected(selector):
                for event in events(picked: selector, in: branch) {
                    learners.forEach { add(.event(event), of: $0, into: &gathered) }
                }
                
            case let .proposition(proposition):
                for learner in learners {
                    gather(.proposition(proposition), written: written?["that"], of: learner, into: &gathered)
                }
                // A stop of knowing a `did` of an event is a stop of knowing the event.
                if ends, case let .did(_, _, event, _) = proposition {
                    add(.event(event), of: entity, into: &gathered)
                }
            }
            
        case let .says(_, _, _, claim):
            gather(claim, written: written?["claim"], into: &gathered)
            
        case let .believes(entity, _, claim, _):
            if let value = written?["claim"] {
                add(.believing(claim, written: value), of: entity, into: &gathered)
            }
            gather(claim, written: written?["claim"], into: &gathered)
            
        case .exists, .location:
            break
        }
    }
    
    // Knowing an event or a proposition, from a `uses` entry or a `learns` effect, and what the proposition holds.
    private func gather(
        _ knowledge: Knowledge,
        written: JSONValue?,
        of entity: String,
        into gathered: inout [String: [FluentTopic]]
    ) {
        switch knowledge {
        case let .event(event):
            add(.event(event), of: entity, into: &gathered)
            
        case let .proposition(proposition):
            guard let written else { return }
            
            add(.knowing(proposition, written: written), of: entity, into: &gathered)
            gather(proposition, written: written, into: &gathered)
        }
    }
    
    // The fluents a proposition holds, and the knowing and believing its `knows` and `believes` with an `entity` hold,
    // itself or in a proposition inside it.
    private func gather(
        _ proposition: Proposition,
        written: JSONValue?,
        into gathered: inout [String: [FluentTopic]]
    ) {
        guard case let .object(object) = written else { return }
        
        switch proposition {
        case let .fluent(fluent, _, _):
            add(fluent, into: &gathered)
            
        case let .knows(entity, _, knowledge, _, _):
            let inner = member(["knows", "that"], of: object)
            if let entity {
                gather(knowledge, written: inner, of: entity, into: &gathered)
            } else if case let .proposition(that) = knowledge {
                gather(that, written: inner, into: &gathered)
            }
            
        case let .believes(entity, _, that, _, _):
            let inner = member(["believes", "that"], of: object)
            if let entity, let inner {
                add(.believing(that, written: inner), of: entity, into: &gathered)
            }
            gather(that, written: inner, into: &gathered)
            
        case let .says(_, _, that, _):
            gather(that, written: member(["says", "that"], of: object), into: &gathered)
            
        case let .not(inner):
            gather(inner, written: object["not"], into: &gathered)
            
        case let .holdsIn(_, inner):
            gather(inner, written: object["holds"], into: &gathered)
            
        default:
            break
        }
    }
    
    // The events of the branch a selector may pick in some history: every one `involves` names a participant of or
    // involves, and every one for `during`, whose times the histories place.
    private func events(picked selector: EventSelector, in branch: String?) -> [String] {
        world.canon.records.compactMap { record in
            guard let event = record.event, event.holds(in: branch) else { return nil }
            guard case let .involves(entity) = selector else { return record.id }
            
            let isParticipant = (event.participants ?? []).contains { $0.entity == entity }
            let isInvolved = (event.involves ?? []).contains { $0.entity == entity }
            
            return isParticipant || isInvolved ? record.id : nil
        }
    }
    
    // The element at `index` of the record's array `name`, an object.
    private func element(_ index: Int, of name: String, in record: CanonRecord) -> JSONObject? {
        guard
            case let .array(elements) = record.object[name],
            elements.indices.contains(index),
            case let .object(object) = elements[index]
        else {
            return nil
        }
        
        return object
    }
    
    // Whether both worlds hold every record the topic names as its reference requires.
    private func isHeld(_ topic: FluentTopic) -> Bool {
        let references: [Reference]
        switch topic {
        case let .fluent(fluent):
            var targets = [fluent.entity]
            if case let .relation(_, _, counterpart) = fluent {
                targets.append(counterpart)
            }
            references = targets.map { Reference(pointer: JSONPointer(), target: $0, requirement: .entity) }
            
        case let .event(event):
            references = [Reference(pointer: JSONPointer(), target: event, requirement: .event)]
            
        case let .knowing(_, written), let .believing(_, written):
            let reader = FormReader()
            let proposition = Proposition(Field(value: written, pointer: JSONPointer()), reader: reader)
            guard proposition != nil else { return false }
            
            references = reader.references
        }
        
        return [world.canon, other].allSatisfy { canon in
            references.allSatisfy { $0.reason(of: "", in: canon) == nil }
        }
    }
}
