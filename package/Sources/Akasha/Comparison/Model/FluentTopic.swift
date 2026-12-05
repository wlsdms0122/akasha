//
//  FluentTopic.swift
//  Akasha
//

/// What an entry of an impact's `fluent` reads of a participant (AKASHA-1, Acceptance): a fluent, knowing an event or
/// a proposition, or believing a proposition. A proposition is held with its value as a record writes it, which
/// `holds` repeats.
enum FluentTopic: Equatable {
    // MARK: - Property
    case fluent(Fluent)
    case event(String)
    case knowing(Proposition, written: JSONValue)
    case believing(Proposition, written: JSONValue)
    
    // MARK: - Initializer
    // MARK: - Public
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
            return .object(JSONObject(distinct: [JSONMember(name: "fluent", value: FluentTopic.json(of: fluent)), at]))
            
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
    /// The fluent's value as AKASHA-5 writes it.
    private static func json(of fluent: Fluent) -> JSONValue {
        let members: [JSONMember]
        let name: String
        switch fluent {
        case let .attribute(entity, key, value):
            name = "attribute"
            members = [
                JSONMember(name: "entity", value: .string(entity)),
                JSONMember(name: "key", value: .string(key)),
                JSONMember(name: "value", value: value)
            ]
            
        case let .relation(entity, relation, counterpart):
            name = "relation"
            members = [
                JSONMember(name: "a", value: .string(entity)),
                JSONMember(name: "relation", value: .string(relation)),
                JSONMember(name: "b", value: .string(counterpart))
            ]
        }
        
        return .object(JSONObject(distinct: [JSONMember(name: name, value: .object(JSONObject(distinct: members)))]))
    }
}
