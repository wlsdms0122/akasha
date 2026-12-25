//
//  FluentTopicReader.swift
//  Akasha
//

/// Gathers the topics of an impact's `fluent` that the records of one world name: of each entity, in each branch, by
/// the records that hold there and by what a record says of the branch with `in`. A topic is left out unless both
/// worlds hold every record it names as its reference requires.
struct FluentTopicReader {
    // MARK: - Property
    /// By branch, by entity, each topic once, in the order found.
    typealias Topics = [String?: [String: [FluentTopic]]]
    
    private let world: WorldHistory
    /// The world compared with it.
    private let other: Canon
    private let wayReader = KnowingWayReader()
    
    // MARK: - Initializer
    init(world: WorldHistory, other: Canon) {
        self.world = world
        self.other = other
    }
    
    // MARK: - Public
    /// By branch, by entity, each topic, but for knowing a `public` event no record names with the entity.
    func topics() -> Topics {
        var gathered: Topics = [:]
        for record in world.canon.records {
            if let entity = record.entity {
                gather(entity, id: record.id, into: &gathered)
            }
            if let statement = record.statement {
                gather(
                    statement.holds,
                    written: record.object["holds"],
                    in: branches.filter { statement.holds(in: $0) },
                    into: &gathered
                )
            }
            guard let event = record.event else { continue }
            
            let held = branches.filter { event.holds(in: $0) }
            for way in wayReader.ways(of: record) {
                gather(way, in: held, into: &gathered)
            }
            for (index, effect) in (event.effects ?? []).enumerated() {
                gather(effect, written: element(index, of: "effects", in: record), in: held, into: &gathered)
            }
        }
        
        return gathered.mapValues { $0.mapValues { $0.filter(isHeld) } }
    }
    
    /// By branch, the `public` events that hold there, which every entity knows.
    func publicEvents() -> [String?: [String]] {
        let events = world.canon.records.filter { $0.event?.isPublic == true && isHeld(.event($0.id)) }
        
        return Dictionary(uniqueKeysWithValues: branches.map { branch in
            (branch, events.filter { $0.event?.holds(in: branch) == true }.map(\.id))
        })
    }
    
    // MARK: - Private
    private var branches: [String?] {
        world.history.map.branches
    }
    
    private func add(_ topic: FluentTopic, of entity: String, in branches: [String?], into gathered: inout Topics) {
        for branch in branches where !(gathered[branch]?[entity] ?? []).contains(topic) {
            gathered[branch, default: [:]][entity, default: []].append(topic)
        }
    }
    
    /// A fluent is a topic of each entity it names: an attribute's `entity`, a relation's `a` and `b`.
    private func add(_ fluent: Fluent, in branches: [String?], into gathered: inout Topics) {
        add(.fluent(fluent), of: fluent.entity, in: branches, into: &gathered)
        if case let .relation(_, _, counterpart, _) = fluent {
            add(.fluent(fluent), of: counterpart, in: branches, into: &gathered)
        }
    }
    
    /// The value at `path` of nested objects.
    private func member(_ path: [String], of object: JSONObject) -> JSONValue? {
        var value: JSONValue? = .object(object)
        for name in path {
            guard case let .object(inner) = value else { return nil }
            
            value = inner[name]
        }
        
        return value
    }
    
    /// An entity's `attributes` and `relations`, which start their fluents before every point of world time.
    private func gather(_ entity: Entity, id: String, into gathered: inout Topics) {
        for fluent in entity.fluents(of: id) {
            add(fluent, in: branches, into: &gathered)
        }
    }
    
    /// An effect's own fluent and the believing of a `believes` effect; the propositions it holds are gathered too.
    private func gather(_ effect: Effect, written: JSONObject?, in branches: [String?], into gathered: inout Topics) {
        if let change = effect.change {
            add(change.fluent, in: branches, into: &gathered)
        }
        switch effect {
        case let .says(_, _, _, claim):
            gather(claim, written: written?["that"], in: branches, into: &gathered)
            
        case let .believes(entity, _, claim, _, _):
            if let value = written?["that"] {
                add(.believing(claim, written: value), of: entity, in: branches, into: &gathered)
            }
            gather(claim, written: written?["that"], in: branches, into: &gathered)
            
        case .exists, .attribute, .relation, .location, .learns:
            break
        }
    }
    
    /// Knowing what a way or a stop of knowing is of, and what its proposition holds: each event a selector may pick,
    /// and for a stop that a `did` of an event, that event too.
    private func gather(_ way: KnowingWay, in branches: [String?], into gathered: inout Topics) {
        switch way.learning {
        case let .event(event):
            add(.event(event), of: way.entity, in: branches, into: &gathered)
            
        case let .selected(selector):
            for branch in branches {
                for event in events(picked: selector, in: branch) {
                    add(.event(event), of: way.entity, in: [branch], into: &gathered)
                }
            }
            
        case let .proposition(proposition):
            gather(.proposition(proposition), written: way.written, of: way.entity, in: branches, into: &gathered)
            if way.isStop, case let .did(_, _, event, _) = proposition {
                add(.event(event), of: way.entity, in: branches, into: &gathered)
            }
        }
    }
    
    /// Knowing an event or a proposition, from a `uses` entry or a `learns` effect, and what the proposition holds.
    private func gather(
        _ knowledge: Knowledge,
        written: JSONValue?,
        of entity: String,
        in branches: [String?],
        into gathered: inout Topics
    ) {
        switch knowledge {
        case let .event(event):
            add(.event(event), of: entity, in: branches, into: &gathered)
            
        case let .proposition(proposition):
            guard let written else { return }
            
            add(.knowing(proposition, written: written), of: entity, in: branches, into: &gathered)
            gather(proposition, written: written, in: branches, into: &gathered)
        }
    }
    
    /// The fluents a proposition holds, and the knowing and believing its `knows` and `believes` with an `entity` hold,
    /// itself or in a proposition inside it.
    private func gather(
        _ proposition: Proposition,
        written: JSONValue?,
        in branches: [String?],
        into gathered: inout Topics
    ) {
        guard case let .object(object) = written else { return }
        
        switch proposition {
        case let .fluent(fluent, _, _):
            add(fluent, in: branches, into: &gathered)
            
        case let .knows(entity, _, knowledge, _, _):
            let inner = member(["knows", "that"], of: object)
            if let entity {
                gather(knowledge, written: inner, of: entity, in: branches, into: &gathered)
            } else if case let .proposition(that) = knowledge {
                gather(that, written: inner, in: branches, into: &gathered)
            }
            
        case let .believes(entity, _, that, _, _):
            let inner = member(["believes", "that"], of: object)
            if let entity, let inner {
                add(.believing(that, written: inner), of: entity, in: branches, into: &gathered)
            }
            gather(that, written: inner, in: branches, into: &gathered)
            
        case let .says(_, _, that, _):
            gather(that, written: member(["says", "that"], of: object), in: branches, into: &gathered)
            
        case let .not(inner):
            gather(inner, written: object["not"], in: branches, into: &gathered)
            
        case let .holdsIn(named, inner):
            let said = branches.contains(named) ? branches : branches + [named]
            gather(inner, written: object["holds"], in: said, into: &gathered)
            
        default:
            break
        }
    }
    
    /// The events of the branch a selector may pick in some history: each its records leave it free to pick
    /// (`EventPicker`), whose times and places the histories decide.
    private func events(picked selector: EventSelector, in branch: String?) -> [String] {
        let picker = EventPicker(selector: selector, containment: PlaceContainment(canon: world.canon))
        
        return world.canon.records.compactMap { record in
            guard let event = record.event, event.holds(in: branch) else { return nil }
            
            return picker.pick(event, id: record.id) == nil ? nil : record.id
        }
    }
    
    /// The element at `index` of the record's array `name`, an object.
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
    
    /// Whether both worlds hold every record the topic names as its reference requires.
    private func isHeld(_ topic: FluentTopic) -> Bool {
        let references: [Reference]
        switch topic {
        case let .fluent(fluent):
            var targets = [fluent.entity]
            if case let .relation(_, _, counterpart, _) = fluent {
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
