//
//  Event.swift
//  Akasha
//

/// A record of type `event` (AKASHA-5, Events).
struct Event: Equatable {
    // MARK: - Property
    let summary: String
    let place: String?
    let participants: [Participant]?
    let involves: [EntityReference]?
    let time: Time?
    let duration: SpanRange?
    let end: Time?
    let isPublic: Bool
    /// Those present were more than `participants` lists, and who else is left to the histories (AKASHA-2, Truth).
    let hasOthers: Bool
    let uses: [Use]?
    let effects: [Effect]?
    /// The recurrence this event is an occurrence of.
    let occurrenceOf: String?
    /// The branches it holds in, every branch where `nil` (AKASHA-9).
    let branches: [String]?
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let summary = reader.string(object.required("summary", in: reader))
        let place = reader.id(object.field("place"), of: .place)
        let participants = reader.array(object.field("participants"))?.compactMap { Participant($0, reader: reader) }
        let involves = reader.array(object.field("involves"))?.compactMap {
            EntityReference(entry: $0, reader: reader)
        }
        let time = Time(object.field("time"), reader: reader)
        let duration = SpanRange(object.field("duration"), reader: reader)
        let end = Time(object.field("end"), reader: reader)
        // AKASHA-8, Events in time: at most one of `duration` and `end`.
        if object.holds("duration"), object.holds("end") {
            reader.report(.form, at: object.pointer)
        }
        let isPublic = reader.flag(object.field("public"), holding: true)
        let hasOthers = reader.flag(object.field("others"), holding: true)
        let uses = reader.array(object.field("uses"))?.compactMap { Use($0, reader: reader) }
        let branches = reader.branches(object.field("branches"))
        let effectEntries = reader.array(object.field("effects"))?.compactMap { field in
            Effect(field, branches: branches, reader: reader).map { (effect: $0, pointer: field.pointer) }
        }
        let changes: [(key: FluentKey, stage: String?, value: JSONValue?, isStart: Bool, pointer: JSONPointer)]
        changes = (effectEntries ?? []).compactMap { entry in
            guard let change = entry.effect.change else { return nil }
            
            let fluent = change.fluent
            
            return (
                key: fluent.key,
                stage: entry.effect.stage,
                value: fluent.value,
                isStart: change.isStart,
                pointer: entry.pointer
            )
        }
        reader.consistentChanges(changes)
        let effects = effectEntries?.map(\.effect)
        let occurrenceOf = reader.id(object.field("occurrence_of"), of: .recurrence(branches: branches))
        guard reader.problemCount == start, let summary else { return nil }
        
        self.summary = summary
        self.place = place
        self.participants = participants
        self.involves = involves
        self.time = time
        self.duration = duration
        self.end = end
        self.isPublic = isPublic
        self.hasOthers = hasOthers
        self.uses = uses
        self.effects = effects
        self.occurrenceOf = occurrenceOf
        self.branches = branches
    }
    
    // MARK: - Public
    /// Whether it holds in `branch` (AKASHA-9, What holds in a branch); `nil` is the one branch of a world without
    /// branches.
    func holds(in branch: String?) -> Bool {
        guard let branch else { return true }
        
        return branches?.contains(branch) ?? true
    }
    
    /// The changes its `exists` effects make to `entity`, in the order of its effects.
    func stageChanges(of entity: String) -> [StageChange] {
        (effects ?? []).compactMap { effect in
            guard case let .exists(changed, change) = effect, changed == entity else { return nil }
            
            return change
        }
    }
    
    // MARK: - Private
}
