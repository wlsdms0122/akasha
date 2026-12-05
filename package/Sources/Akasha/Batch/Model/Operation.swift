//
//  Operation.swift
//  Akasha
//

/// An operation of a batch that has the form to be applied, with its index in `ops`.
enum Operation {
    // MARK: - Property
    case put(Record, index: Int)
    case delete(String, index: Int)
    
    /// As a batch of its form writes it, which the log keeps.
    var json: JSONValue {
        switch self {
        case let .put(record, _):
            return operation("put", JSONMember(name: "record", value: .object(record.object)))
            
        case let .delete(id, _):
            return operation("delete", JSONMember(name: "id", value: .string(id)))
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
    private func operation(_ name: String, _ member: JSONMember) -> JSONValue {
        .object(JSONObject(distinct: [JSONMember(name: "op", value: .string(name)), member]))
    }
}
