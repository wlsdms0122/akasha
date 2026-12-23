//
//  FieldChange.swift
//  Akasha
//

/// An item of a record whose values in two versions are not equal: an entry of a top-level array, a member of
/// `attributes`, or another top-level field, named by a JSON Pointer within the record.
enum FieldChange: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"field": <JSON Pointer>, "change": "added" | "removed" | "changed"}"#
    static let fields = [
        "field: the item: /<name>/<n> for an entry of an array, /attributes/<key> for a member of attributes, "
            + "/<name> for another top-level field",
        #"change: "added" where only the new version has it, "removed" where only the old one does, "changed" "#
            + "otherwise"
    ]
    
    case added(String)
    case removed(String)
    case changed(String)
    
    var field: String {
        switch self {
        case let .added(field), let .removed(field), let .changed(field):
            return field
        }
    }
    
    var json: JSONValue {
        switch self {
        case let .added(field):
            return entry(field, change: "added")
            
        case let .removed(field):
            return entry(field, change: "removed")
            
        case let .changed(field):
            return entry(field, change: "changed")
        }
    }
    
    // MARK: - Initializer
    /// The change of the item at `field` from `old` to `new`, `nil` where they are equal.
    init?(field: JSONPointer, old: JSONValue?, new: JSONValue?) {
        switch (old, new) {
        case (.none, .none):
            return nil
            
        case (.none, .some):
            self = .added(field.text)
            
        case (.some, .none):
            self = .removed(field.text)
            
        case let (.some(old), .some(new)):
            guard old != new else { return nil }
            
            self = .changed(field.text)
        }
    }
    
    // MARK: - Lifecycle
    static func == (lhs: FieldChange, rhs: FieldChange) -> Bool {
        lhs.json == rhs.json
    }
    
    // MARK: - Public
    /// Whether the item lies in the top-level field `name`: is it, or an entry or a member of it.
    func isIn(_ name: String) -> Bool {
        let pointer = JSONPointer().appending(name).text
        
        return field == pointer || field.hasPrefix(pointer + "/")
    }
    
    // MARK: - Private
    private func entry(_ field: String, change: String) -> JSONValue {
        let members = [
            JSONMember(name: "field", value: .string(field)),
            JSONMember(name: "change", value: .string(change))
        ]
        
        return .object(JSONObject(distinct: members))
    }
}
