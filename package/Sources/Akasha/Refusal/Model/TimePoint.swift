//
//  TimePoint.swift
//  Akasha
//

/// A point a time refusal names.
enum TimePoint: Hashable, Sendable {
    // MARK: - Property
    /// Its forms and what each names, as help gives them.
    static let forms = [
        #"{"event": <id>, "point": "start" | "end"}: an event's point"#,
        #"{"event": <id>, "entry": <n>, "point": "start" | "end"}: the point the from, for start, or the to, for "#
            + "end, of the event's participant entry at index n, from 0, places",
        #"{"event": <id>, "effect": <n>}: the point of the lapse of the event's effect at index n"#,
        #"{"calendar": <id>, "era"?: <name>}: a calendar's start, or an era's"#,
        #"{"recurrence": <id>}: a recurrence's first point"#
    ]
    
    case event(String, Boundary)
    /// The point an entry of the event's `participants` places, by its index: `from` its start, `to` its end.
    case entry(String, index: Int, Boundary)
    /// The point of the lapse of the event's effect at `effect`, its index in `effects`.
    case lapse(String, effect: Int)
    /// A calendar's start, or one of its eras' by name.
    case calendar(String, era: String?)
    /// A recurrence's first point.
    case recurrence(String)
    
    var json: JSONValue {
        switch self {
        case let .event(id, boundary):
            return object([JSONMember(name: "event", value: .string(id)), point(boundary)])
            
        case let .entry(id, index, boundary):
            let event = JSONMember(name: "event", value: .string(id))
            
            return object([event, JSONMember(name: "entry", value: JSONValue(index)), point(boundary)])
            
        case let .lapse(id, effect):
            let event = JSONMember(name: "event", value: .string(id))
            
            return object([event, JSONMember(name: "effect", value: JSONValue(effect))])
            
        case let .calendar(id, era):
            let era = era.map { [JSONMember(name: "era", value: .string($0))] } ?? []
            
            return object([JSONMember(name: "calendar", value: .string(id))] + era)
            
        case let .recurrence(id):
            return object([JSONMember(name: "recurrence", value: .string(id))])
        }
    }
    
    /// Its place among points: by its record's id, then an event's own points before its entries' and its entries'
    /// before its lapses', entries and lapses by index, then a start before an end and a calendar's start before its
    /// eras', eras by name. Ids are unique across all types, so points of two kinds never meet past the id; an array
    /// follows every number, which puts a lapse after every entry.
    var key: JSONValue {
        switch self {
        case let .event(id, boundary):
            return .array([.string(id), .null, rank(boundary)])
            
        case let .entry(id, index, boundary):
            return .array([.string(id), JSONValue(index), rank(boundary)])
            
        case let .lapse(id, effect):
            return .array([.string(id), .array([JSONValue(effect)])])
            
        case let .calendar(id, era):
            return .array([.string(id), JSONValue(era)])
            
        case let .recurrence(id):
            return .array([.string(id)])
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
    private func object(_ members: [JSONMember]) -> JSONValue {
        .object(JSONObject(distinct: members))
    }
    
    private func point(_ boundary: Boundary) -> JSONMember {
        JSONMember(name: "point", value: .string(boundary.rawValue))
    }
    
    private func rank(_ boundary: Boundary) -> JSONValue {
        JSONValue(boundary == .start ? 0 : 1)
    }
}
