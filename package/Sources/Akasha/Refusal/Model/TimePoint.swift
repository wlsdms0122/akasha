//
//  TimePoint.swift
//  Akasha
//

/// A point a time refusal names (AKASHA-1, Refusals).
enum TimePoint: Hashable, Sendable {
    // MARK: - Property
    case event(String, Boundary)
    /// The point an entry of the event's `participants` places, by its index: `from` its start, `to` its end.
    case entry(String, index: Int, Boundary)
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
            
        case let .calendar(id, era):
            let era = era.map { [JSONMember(name: "era", value: .string($0))] } ?? []
            
            return object([JSONMember(name: "calendar", value: .string(id))] + era)
            
        case let .recurrence(id):
            return object([JSONMember(name: "recurrence", value: .string(id))])
        }
    }
    
    /// Its place among points: by its record's id, then an event's own points before its entries' and entries by
    /// index, then a start before an end and a calendar's start before its eras', eras by name. Ids are unique across
    /// all types, so points of two kinds never meet past the id.
    var key: JSONValue {
        switch self {
        case let .event(id, boundary):
            return .array([.string(id), .null, rank(boundary)])
            
        case let .entry(id, index, boundary):
            return .array([.string(id), JSONValue(index), rank(boundary)])
            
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
