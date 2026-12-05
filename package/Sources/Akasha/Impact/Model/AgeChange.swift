//
//  AgeChange.swift
//  Akasha
//

/// An entry of an impact's `age`: a participant entry whose ages at the start of its presence differ before and after
/// a batch, each as AKASHA-8 writes them, `null` where the entity has none there or, before, where the event is new
/// (AKASHA-1, Acceptance).
struct AgeChange: Equatable, Sendable {
    // MARK: - Property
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
