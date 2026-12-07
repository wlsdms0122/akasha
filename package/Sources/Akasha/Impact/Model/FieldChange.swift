//
//  FieldChange.swift
//  Akasha
//

/// A top-level field whose values in two versions of a record are not equal.
enum FieldChange: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"field": <string>, "change": "added" | "removed" | "changed", "gains"?: [<entity id>], "#
        + #""loses"?: [<entity id>]}"#
    static let fields = [
        "field: the field's name",
        #"change: "added" where only the new version has it, "removed" where only the old one does, "changed" "#
            + "otherwise",
        #"gains, loses: with "changed", for an array of objects each with an entity in both versions, the entity "#
            + "ids only the new array holds, and those only the old one holds"
    ]
    
    case added(String)
    case removed(String)
    /// With the entities its array gains and loses, where in both versions it is an array of objects each with an
    /// entity.
    case changed(String, entities: EntityChange?)
    
    var field: String {
        switch self {
        case let .added(field), let .removed(field), let .changed(field, _):
            return field
        }
    }
    
    var json: JSONValue {
        switch self {
        case let .added(field):
            return entry(field, change: "added", entities: [])
            
        case let .removed(field):
            return entry(field, change: "removed", entities: [])
            
        case let .changed(field, entities):
            return entry(field, change: "changed", entities: entities?.members ?? [])
        }
    }
    
    // MARK: - Initializer
    /// The change of the field `field` from `old` to `new`, `nil` where they are equal.
    init?(field: String, old: JSONValue?, new: JSONValue?) {
        switch (old, new) {
        case (.none, .none):
            return nil
            
        case (.none, .some):
            self = .added(field)
            
        case (.some, .none):
            self = .removed(field)
            
        case let (.some(old), .some(new)):
            guard old != new else { return nil }
            
            self = .changed(field, entities: EntityChange(old: old, new: new))
        }
    }
    
    // MARK: - Lifecycle
    static func == (lhs: FieldChange, rhs: FieldChange) -> Bool {
        lhs.json == rhs.json
    }
    
    // MARK: - Public
    // MARK: - Private
    private func entry(_ field: String, change: String, entities: [JSONMember]) -> JSONValue {
        let members = [
            JSONMember(name: "field", value: .string(field)),
            JSONMember(name: "change", value: .string(change))
        ]
        
        return .object(JSONObject(distinct: members + entities))
    }
}
