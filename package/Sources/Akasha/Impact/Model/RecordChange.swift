//
//  RecordChange.swift
//  Akasha
//

/// An entry of an impact's `records`: an id held on one side only, or whose records before and after are not equal.
enum RecordChange: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"id": <id>, "change": "added" | "replaced" | "deleted", "range"?: <range>, "#
        + #""fields"?: [<field change>]}"#
    static let fields = [
        "id: the record",
        #"change: "added" where only the world after holds it, "deleted" where only the world before does, "#
            + #""replaced" where its two versions are not equal"#,
        "range: for an added event, its range",
        "fields: for a replaced record, each item that differs, a <field change> \(FieldChange.form)"
    ] + FieldChange.fields.map { "  \($0)" }
    
    /// For an added event, with its range as JSON.
    case added(String, range: JSONValue? = nil)
    /// With the items that differ, by the top-level field each is in, then by position or key.
    case replaced(String, fields: [FieldChange])
    case deleted(String)
    
    var id: String {
        switch self {
        case let .added(id, _), let .replaced(id, _), let .deleted(id):
            return id
        }
    }
    
    var json: JSONValue {
        switch self {
        case let .added(id, range):
            let member = range.map { [JSONMember(name: "range", value: $0)] } ?? []
            
            return entry(id, change: "added", fields: member)
            
        case let .replaced(id, fields):
            let member = JSONMember(name: "fields", value: .array(fields.map(\.json)))
            
            return entry(id, change: "replaced", fields: [member])
            
        case let .deleted(id):
            return entry(id, change: "deleted", fields: [])
        }
    }
    
    // MARK: - Initializer
    /// The change from `old` to `new` of the record with `id`, `nil` where there is none.
    init?(id: String, old: Record?, new: Record?) {
        switch (old, new) {
        case (.none, .none):
            return nil
            
        case (.none, .some):
            self = .added(id)
            
        case (.some, .none):
            self = .deleted(id)
            
        case let (.some(old), .some(new)):
            guard old != new else { return nil }
            
            self = .replaced(id, fields: RecordChange.fields(from: old.object, to: new.object))
        }
    }
    
    // MARK: - Lifecycle
    static func == (lhs: RecordChange, rhs: RecordChange) -> Bool {
        lhs.json == rhs.json
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The items of the two versions that differ: the entries of an array both hold by position, the members of
    /// `attributes` both hold by key, and any other top-level field whole.
    private static func fields(from old: JSONObject, to new: JSONObject) -> [FieldChange] {
        var fields: [FieldChange] = []
        for name in names(of: old, new) {
            let field = JSONPointer().appending(name)
            switch (old[name], new[name]) {
            case let (.array(oldEntries)?, .array(newEntries)?):
                for index in 0..<max(oldEntries.count, newEntries.count) {
                    let change = FieldChange(
                        field: field.appending(index),
                        old: oldEntries.indices.contains(index) ? oldEntries[index] : nil,
                        new: newEntries.indices.contains(index) ? newEntries[index] : nil
                    )
                    if let change {
                        fields.append(change)
                    }
                }
                
            case let (.object(oldMembers)?, .object(newMembers)?) where name == "attributes":
                for key in names(of: oldMembers, newMembers) {
                    let change = FieldChange(field: field.appending(key), old: oldMembers[key], new: newMembers[key])
                    if let change {
                        fields.append(change)
                    }
                }
                
            case let (oldValue, newValue):
                if let change = FieldChange(field: field, old: oldValue, new: newValue) {
                    fields.append(change)
                }
            }
        }
        
        return fields
    }
    
    /// The names of the members either object holds, each once, in ascending code point order.
    private static func names(of old: JSONObject, _ new: JSONObject) -> [String] {
        let added = new.members.filter { old[$0.name] == nil }.map(\.name)
        
        return (old.members.map(\.name) + added).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
    
    private func entry(_ id: String, change: String, fields: [JSONMember]) -> JSONValue {
        let members = [JSONMember(name: "id", value: .string(id)), JSONMember(name: "change", value: .string(change))]
        
        return .object(JSONObject(distinct: members + fields))
    }
}
