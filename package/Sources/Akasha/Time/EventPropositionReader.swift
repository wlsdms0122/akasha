//
//  EventPropositionReader.swift
//  Akasha
//

/// Reads `did` and `says` in `branch`. Of an event with `others`, `did` of an entity none of its entries has is the
/// history's choice (`ChoiceTable`), one in every branch, which holds only together with an instant of the event at
/// which the stage is located at the event's place in each branch the event holds in, and fails freely.
struct EventPropositionReader {
    // MARK: - Property
    private let events: [String: Event]
    private let branch: String?
    private let stageReader: StageTimeReader
    private let map: StageMap
    private let choices: ChoiceTable
    /// By branch.
    private let whereabouts: [String?: WhereaboutsReader]
    private let table: PointTable
    
    // MARK: - Initializer
    init(
        canon: Canon,
        branch: String?,
        stageReader: StageTimeReader,
        map: StageMap,
        choices: ChoiceTable,
        whereabouts: [String?: WhereaboutsReader],
        table: PointTable
    ) {
        var events: [String: Event] = [:]
        for record in canon.records {
            if let event = record.event {
                events[record.id] = event
            }
        }
        
        self.events = events
        self.branch = branch
        self.stageReader = stageReader
        self.map = map
        self.choices = choices
        self.whereabouts = whereabouts
        self.table = table
    }
    
    // MARK: - Public
    /// The constraint the proposition makes, or its negation; `.unknown` where it is not read.
    func constraints(of proposition: Proposition, isNegated: Bool) -> [TimeConstraint] {
        switch proposition {
        case let .did(entity, stage, event, role):
            return did(entity, stage: stage, event: event, role: role, isNegated: isNegated)
            
        case let .says(entity, stage, that, event):
            return [says(entity, stage: stage, that: that, event: event, isNegated: isNegated)]
            
        default:
            return [.unknown]
        }
    }
    
    /// Where the stage took part in the event, in `role` where one is given, as one none of the event's entries means,
    /// and so was there at the event's presence of it, located at the event's place, as a stage of its entity was in
    /// each other branch the event holds in; negated, where it did not.
    func partaking(_ key: StageKey, at event: String, role: CodePointString?, isNegated: Bool) -> [TimeConstraint] {
        guard let read = events[event] else { return [.unknown] }
        
        return partaking(key, at: event, read, role: role, isNegated: isNegated).constraints
    }
    
    // MARK: - Private
    /// Some entry of the entity, in the role, means the stage: one alternative for each entry, each holding its
    /// presence; negated, every entry means another stage.
    private func did(
        _ entity: String?,
        stage: String?,
        event id: String,
        role: CodePointString?,
        isNegated: Bool
    ) -> [TimeConstraint] {
        guard let event = events[id] else { return [.unknown] }
        guard event.holds(in: branch) else { return [constant(false, isNegated: isNegated)] }
        guard let entity else { return [constant(true, isNegated: isNegated)] }
        
        var means: [TimeConstraint] = []
        for (index, participant) in (event.participants ?? []).enumerated() {
            guard participant.entity == entity, role == nil || participant.role == role else { continue }
            guard let stage else { return [constant(true, isNegated: isNegated)] }
            
            means.append(stageReader.meaning(
                StageKey(entity: entity, start: stage),
                by: EventReference(participant, at: index, in: id, table: table),
                isHeld: true,
                isNegated: isNegated
            ))
        }
        
        let meant = DefinitionalForm(combining(means, isNegated: isNegated))
        guard event.hasOthers else { return meant.constraints }
        
        return map.stages(meant: entity, stage: stage, at: nil).reduce(meant) { result, key in
            let part = partaking(key, at: id, event, role: role, isNegated: isNegated)
            
            return isNegated ? result.and(part) : result.or(part)
        }.constraints
    }
    
    /// Where the stage took part in the event, in the role where one is given, in the reader's branch, as one none of
    /// the event's entries means there, and in each other branch the event holds in some stage of its entity did;
    /// negated, where it did not take part so here.
    private func partaking(
        _ key: StageKey,
        at id: String,
        _ event: Event,
        role: CodePointString?,
        isNegated: Bool
    ) -> DefinitionalForm {
        let own = partaking(key, at: id, event, role: role, in: branch, isNegated: isNegated)
        
        return map.branches(of: id).filter { $0 != branch }.reduce(own) { result, other in
            // A failing side reads the choices of the other branches as well, which bear on this one.
            let others = map.reading(in: other).readings(of: key.entity).map { stage in
                partaking(stage, at: id, event, role: role, in: other, isNegated: isNegated)
            }
            
            return isNegated ? result : result.and(others.reduce(DefinitionalForm(.never)) { $0.or($1) })
        }
    }
    
    /// The same in `read` alone, where the stage holds an instant of the event at which it is located at its place;
    /// with the definitions of the nodes the readings of the place make.
    private func partaking(
        _ key: StageKey,
        at id: String,
        _ event: Event,
        role: CodePointString?,
        in read: String?,
        isNegated: Bool
    ) -> DefinitionalForm {
        guard map.frame(of: key, in: read) != nil, let whereabouts = whereabouts[read] else {
            return DefinitionalForm(isNegated ? .always : .never)
        }
        
        let choices = choices.reading(in: read)
        let entries = (event.participants ?? []).enumerated().filter { $0.element.entity == key.entity }
        let meant = entries.map { index, participant in
            whereabouts.meaning(
                key,
                by: EventReference(participant, at: index, in: id, table: table),
                isNegated: !isNegated
            )
        }
        // One an entry means is no one beside the list.
        guard !meant.contains(where: { isNegated ? $0.isAlways : $0.isNever }) else {
            return DefinitionalForm(isNegated ? .always : .never)
        }
        
        let took = ([nil] + (role.map { [$0] } ?? [])).map { role in
            choices.truth(of: choices.participation(of: key, at: id, role: role), isNegated: isNegated)
        }
        let result = (meant + took).reduce(isNegated ? TimeConstraint.never : .always) { result, part in
            isNegated ? result.or(part) : result.and(part)
        }
        guard !isNegated else {
            // To take part is to be there, so where it was then is read as well.
            choices.note(presenceOf: key, at: id)
            
            return DefinitionalForm(result)
        }
        return DefinitionalForm(result).and(whereabouts.present(key, at: id, place: event.place))
    }
    
    /// Some `says` effect of the entity whose claim is equal to `that` means the stage, holding the event.
    private func says(
        _ entity: String,
        stage: String?,
        that: Proposition,
        event id: String,
        isNegated: Bool
    ) -> TimeConstraint {
        guard let event = events[id] else { return .unknown }
        guard event.holds(in: branch) else { return constant(false, isNegated: isNegated) }
        
        var means: [TimeConstraint] = []
        for (index, effect) in (event.effects ?? []).enumerated() {
            guard case let .says(speaker, named, _, claim) = effect, speaker == entity, claim == that else { continue }
            guard let stage else { return constant(true, isNegated: isNegated) }
            
            means.append(stageReader.meaning(
                StageKey(entity: entity, start: stage),
                by: EventReference(entity: entity, stage: named, effect: index, in: id, table: table),
                isHeld: false,
                isNegated: isNegated
            ))
        }
        
        return combining(means, isNegated: isNegated)
    }
    
    /// Some of them, or, negated, all of their negations.
    private func combining(_ means: [TimeConstraint], isNegated: Bool) -> TimeConstraint {
        means.reduce(isNegated ? .always : .never) { result, mean in
            isNegated ? result.and(mean) : result.or(mean)
        }
    }
    
    private func constant(_ holds: Bool, isNegated: Bool) -> TimeConstraint {
        holds != isNegated ? .always : .never
    }
}
