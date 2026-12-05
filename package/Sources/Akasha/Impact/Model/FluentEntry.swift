//
//  FluentEntry.swift
//  Akasha
//

/// An entry of an impact's `fluent`: a proposition read at the start of an event that exists before and after a
/// batch, a fluent, knowing or believing of one of its participants, whose truth there differs (AKASHA-1,
/// Acceptance). Each truth is `"true"`, `"false"` or `"open"`, and `nil` on a side that does not read it.
struct FluentEntry: Equatable, Sendable {
    // MARK: - Property
    let event: String
    /// The proposition read.
    let holds: JSONValue
    /// `holds` in the compact form, which orders the part after `event`.
    let key: String
    let old: String?
    let new: String?
    /// The branch it is read in, in a world with branches.
    let branch: String?
    
    var json: JSONValue {
        let members = [
            JSONMember(name: "event", value: .string(event)),
            JSONMember(name: "holds", value: holds),
            JSONMember(name: "old", value: JSONValue(old)),
            JSONMember(name: "new", value: JSONValue(new))
        ]
        let branch = branch.map { [JSONMember(name: "branch", value: .string($0))] } ?? []
        
        return .object(JSONObject(distinct: members + branch))
    }
    
    // MARK: - Initializer
    init(event: String, holds: JSONValue, key: String, old: String?, new: String?, branch: String?) {
        self.event = event
        self.holds = holds
        self.key = key
        self.old = old
        self.new = new
        self.branch = branch
    }
    
    // MARK: - Public
    /// By `event`, then `key`, then `branch`, each in ascending code point order.
    func precedes(_ other: FluentEntry) -> Bool {
        let keys = [event, key, branch ?? ""]
        let otherKeys = [other.event, other.key, other.branch ?? ""]
        for (key, otherKey) in zip(keys, otherKeys) where !key.utf8.elementsEqual(otherKey.utf8) {
            return key.utf8.lexicographicallyPrecedes(otherKey.utf8)
        }
        
        return false
    }
    
    // MARK: - Private
}
