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
        "fields: for a replaced record, each top-level field that differs, a <field change> \(FieldChange.form)"
    ] + FieldChange.fields.map { "  \($0)" }
    
    /// For an added event, with its range as JSON.
    case added(String, range: JSONValue? = nil)
    /// With the fields that differ, in ascending code point order of their names.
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
            
            let kept = old.object.members.compactMap { member in
                FieldChange(field: member.name, old: member.value, new: new.object[member.name])
            }
            let added = new.object.members.filter { old.object[$0.name] == nil }.map { FieldChange.added($0.name) }
            let fields = (kept + added).sorted { $0.field.utf8.lexicographicallyPrecedes($1.field.utf8) }
            self = .replaced(id, fields: fields)
        }
    }
    
    // MARK: - Lifecycle
    static func == (lhs: RecordChange, rhs: RecordChange) -> Bool {
        lhs.json == rhs.json
    }
    
    // MARK: - Public
    // MARK: - Private
    private func entry(_ id: String, change: String, fields: [JSONMember]) -> JSONValue {
        let members = [JSONMember(name: "id", value: .string(id)), JSONMember(name: "change", value: .string(change))]
        
        return .object(JSONObject(distinct: members + fields))
    }
}
