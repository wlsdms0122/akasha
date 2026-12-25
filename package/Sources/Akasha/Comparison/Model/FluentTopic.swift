//
//  FluentTopic.swift
//  Akasha
//

/// What an entry of an impact's `fluent` reads of a participant: a fluent, knowing an event or a proposition, or
/// believing a proposition. A proposition is held with its value as a record writes it, which `holds` repeats; two
/// topics of one proposition are one, whatever form each is written in.
enum FluentTopic: Equatable {
    // MARK: - Property
    case fluent(Fluent)
    case event(String)
    case knowing(Proposition, written: JSONValue)
    case believing(Proposition, written: JSONValue)
    
    // MARK: - Initializer
    // MARK: - Lifecycle
    static func == (topic: FluentTopic, other: FluentTopic) -> Bool {
        switch (topic, other) {
        case let (.fluent(fluent), .fluent(otherFluent)):
            return fluent == otherFluent
            
        case let (.event(event), .event(otherEvent)):
            return event == otherEvent
            
        case let (.knowing(proposition, _), .knowing(otherProposition, _)),
            let (.believing(proposition, _), .believing(otherProposition, _)):
            return proposition == otherProposition
            
        default:
            return false
        }
    }
    
    // MARK: - Public
    /// The entity on whose line the topic of `entity` is read: a fluent's own, a relation's `a`, and for knowing and
    /// believing `entity`.
    func lineOwner(of entity: String) -> String {
        guard case let .fluent(fluent) = self else { return entity }
        
        return fluent.entity
    }
    
    /// The proposition read of `entity` at the start of `event`.
    func proposition(of entity: String, at event: String) -> Proposition {
        let moment = Moment.anchor(Anchor(event: event, point: .start))
        switch self {
        case let .fluent(fluent):
            return .fluent(fluent, stage: nil, at: moment)
            
        case let .event(known):
            return .knows(entity: entity, stage: nil, knowledge: .event(known), at: moment, except: nil)
            
        case let .knowing(proposition, _):
            return .knows(entity: entity, stage: nil, knowledge: .proposition(proposition), at: moment, except: nil)
            
        case let .believing(proposition, _):
            return .believes(entity: entity, stage: nil, that: proposition, at: moment, except: nil)
        }
    }
    
    /// `proposition(of:at:)` as the entry's `holds` writes it.
    func json(of entity: String, at event: String) -> JSONValue {
        let at = JSONMember(name: "at", value: .string(event))
        let subject = JSONMember(name: "entity", value: .string(entity))
        let name: String
        let members: [JSONMember]
        switch self {
        case let .fluent(fluent):
            return .object(JSONObject(distinct: [JSONMember(name: "fluent", value: fluent.json), at]))
            
        case let .event(known):
            name = "knows"
            members = [subject, JSONMember(name: "event", value: .string(known)), at]
            
        case let .knowing(_, written):
            name = "knows"
            members = [subject, JSONMember(name: "that", value: written), at]
            
        case let .believing(_, written):
            name = "believes"
            members = [subject, JSONMember(name: "that", value: written), at]
        }
        
        return .object(JSONObject(distinct: [JSONMember(name: name, value: .object(JSONObject(distinct: members)))]))
    }
    
    // MARK: - Private
}
