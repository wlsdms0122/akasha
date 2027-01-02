//
//  Event.swift
//  Akasha
//

/// A record of type `event`.
struct Event: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""summary": <string>, what happened, in the author's words"#,
        #""place"?: <place id>, where it happens"#,
        #""participants"?: [<participant>], those present"#,
        #""involves"?: [{"entity": <entity id>, "stage"?: <event id>}], those it concerns who are not present"#,
        #""time"?: <time>, places its start, and its end too where it has neither duration nor end"#,
        #""duration"?: <span>, how long it lasts"#,
        #""end"?: <time>, places its end"#,
        #""public"?: true, everyone comes to know it"#,
        #""others"?: true, more were present than participants lists"#,
        #""uses"?: [{"entity": <entity id>, "stage"?: <event id>, and "of": <event id> or "that": <proposition>}], "#
            + "what each entity named acts on knowing",
        #""effects"?: [<effect>], what it changes, at its end, but an exists start, at its start"#,
        #""occurrence_of"?: <recurrence id>, it is an occurrence of the recurrence"#,
        #""branches"?: [<branch id>], at least one, each once: it holds in these branches alone"#
    ]
    /// Its fields Akasha computes nothing from, which are for people.
    static let unreadFields: Set<String> = ["summary"]
    
    let summary: String
    let place: String?
    let participants: [Participant]?
    let involves: [EntityReference]?
    let time: Time?
    let duration: SpanRange?
    let end: Time?
    let isPublic: Bool
    /// Those present were more than `participants` lists, and who else is left to the histories.
    let hasOthers: Bool
    let uses: [Use]?
    let effects: [Effect]?
    /// The recurrence this event is an occurrence of.
    let occurrenceOf: String?
    /// The branches it holds in, every branch where `nil`.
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
        let isPublic = reader.flag(object.field("public"), holding: true)
        let hasOthers = reader.flag(object.field("others"), holding: true)
        let uses = reader.array(object.field("uses"))?.compactMap { Use($0, reader: reader) }
        let branches = reader.branches(object.field("branches"))
        let effectEntries = reader.array(object.field("effects"))?.compactMap { field in
            Effect(field, branches: branches, reader: reader).map { (effect: $0, pointer: field.pointer) }
        }
        let changes: [(key: ChangeKey, stage: String?, value: JSONValue?, isStart: Bool, pointer: JSONPointer)]
        changes = (effectEntries ?? []).compactMap { entry in
            guard let change = entry.effect.keyedChange else { return nil }
            
            return (
                key: change.key,
                stage: entry.effect.stage,
                value: change.value,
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
    /// Whether it holds in `branch`; `nil` is the one branch of a world without branches.
    func holds(in branch: String?) -> Bool {
        guard let branch else { return true }
        
        return branches?.contains(branch) ?? true
    }
    
    /// The references to entities it holds beside its `participants`, but for what an `exists` effect starts or stops.
    var referring: [EntityReference] {
        let users = (uses ?? []).map { EntityReference(entity: $0.entity, stage: $0.stage) }
        let changed = (effects ?? []).flatMap(\.referring)
        
        return (involves ?? []) + users + changed
    }
    
    /// The propositions it asserts as a statement does: that of each `learns` effect without `ends`, and of each `uses`
    /// entry.
    var asserted: [Proposition] {
        let learned: [Proposition] = (effects ?? []).compactMap { effect in
            guard case let .learns(_, _, .proposition(proposition), _, _, false, _) = effect else { return nil }
            
            return proposition
        }
        let used: [Proposition] = (uses ?? []).compactMap { use in
            guard case let .proposition(proposition) = use.knowledge else { return nil }
            
            return proposition
        }
        
        return learned + used
    }
    
    /// Whether the entity is a participant of it, is involved in it, or is named by one of its effects
    /// (`Effect.named`).
    func names(_ entity: String) -> Bool {
        (participants ?? []).contains { $0.entity == entity }
            || (involves ?? []).contains { $0.entity == entity }
            || (effects ?? []).contains { $0.named.contains(entity) }
    }
    
    /// Its place references, the event being `id`, each with the instants it holds: its `place` over the event, the
    /// `place` of each entry of its `participants` over the entry's presence, and the `place` of each `location` effect
    /// at the event's end.
    func placeReferences(id: String) -> [PlaceReference] {
        let start = TimePoint.event(id, .start)
        let end = TimePoint.event(id, .end)
        var references = place.map { [PlaceReference(place: $0, span: .span(start, end))] } ?? []
        for (index, participant) in (participants ?? []).enumerated() {
            guard let place = participant.place else { continue }
            
            let from = participant.from == nil ? start : .entry(id, index: index, .start)
            let to = participant.to == nil ? end : .entry(id, index: index, .end)
            references.append(PlaceReference(place: place, span: .span(from, to)))
        }
        for effect in effects ?? [] {
            if case let .location(_, _, place, _, _) = effect {
                references.append(PlaceReference(place: place, span: .span(end, end)))
            }
        }
        
        return references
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
