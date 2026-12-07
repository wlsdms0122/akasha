//
//  AgeChange.swift
//  Akasha
//

/// An entry of an impact's `age`: a participant entry whose ages at the start of its presence differ before and after
/// a batch, each as `AgeRange` writes them, `null` where the entity has none there or, before, where the event is new.
struct AgeChange: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"event": <event id>, "entity": <entity id>, "stage": <event id> | null, "#
        + #""old": <ages> | null, "new": <ages> | null}"#
    static let fields = [
        "event, entity: the event and the entry's entity",
        "stage: the entry's stage, null where it has none",
        "old, new: the ages of the stage it means at the start of its presence, before, null where the event is new, "
            + "and after; each null where the entity has none there"
    ]
    
    let event: String
    let entity: String
    /// The entry's `stage`.
    let stage: String?
    let old: JSONValue
    let new: JSONValue
    /// The branch it is read in, in a world with branches.
    let branch: String?
    
    var json: JSONValue {
        let members = [
            JSONMember(name: "event", value: .string(event)),
            JSONMember(name: "entity", value: .string(entity)),
            JSONMember(name: "stage", value: JSONValue(stage)),
            JSONMember(name: "old", value: old),
            JSONMember(name: "new", value: new)
        ]
        let branch = branch.map { [JSONMember(name: "branch", value: .string($0))] } ?? []
        
        return .object(JSONObject(distinct: members + branch))
    }
    
    // MARK: - Initializer
    init(event: String, entity: String, stage: String?, old: JSONValue, new: JSONValue, branch: String?) {
        self.event = event
        self.entity = entity
        self.stage = stage
        self.old = old
        self.new = new
        self.branch = branch
    }
    
    // MARK: - Public
    // MARK: - Private
}
