//
//  EventPropositionReader.swift
//  Akasha
//

/// Reads `did` and `says` in `branch`. Of an event with `others`, `did` of an entity none of its entries has is the
/// history's choice (`ChoiceTable`), which holds only together with an instant of the event at which the stage is
/// located at the event's place, and fails freely.
struct EventPropositionReader {
    // MARK: - Property
    private let events: [String: Event]
    private let branch: String?
    private let stageReader: StageTimeReader
    private let map: StageMap
    private let choices: ChoiceTable
    private let whereabouts: WhereaboutsReader
    private let table: PointTable
    
    // MARK: - Initializer
    init(
        canon: Canon,
        branch: String?,
        stageReader: StageTimeReader,
        map: StageMap,
        choices: ChoiceTable,
        whereabouts: WhereaboutsReader,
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
    
    /// Where the stage took part in the event, in `role` where one is given, as one none of the event's entries has,
    /// and so was there at the event's presence of it, located at the event's place; negated, where it did not.
    func partaking(_ key: StageKey, at event: String, role: CodePointString?, isNegated: Bool) -> [TimeConstraint] {
        partaking(key, at: event, place: events[event]?.place, role: role, isNegated: isNegated).constraints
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
        
        let participants = event.participants ?? []
        if event.hasOthers, !participants.contains(where: { $0.entity == entity }) {
            return taking(entity, stage: stage, event: id, place: event.place, role: role, isNegated: isNegated)
        }
        
        var means: [TimeConstraint] = []
        for (index, participant) in participants.enumerated() {
            guard participant.entity == entity, role == nil || participant.role == role else { continue }
            guard let stage else { return [constant(true, isNegated: isNegated)] }
            
            means.append(stageReader.meaning(
                StageKey(entity: entity, start: stage),
                by: EventReference(participant, at: index, in: id, table: table),
                isHeld: true,
                isNegated: isNegated
            ))
        }
        
        return [combining(means, isNegated: isNegated)]
    }
    
    /// Some stage of the entity, the one `stage` names where given, took part in the event, in the role where one is
    /// given, and holds an instant of it at which it is located at `place`; negated, none of them took part so. With
    /// the definitions of the nodes the readings of `place` make.
    private func taking(
        _ entity: String,
        stage: String?,
        event id: String,
        place: String?,
        role: CodePointString?,
        isNegated: Bool
    ) -> [TimeConstraint] {
        var result = DefinitionalForm(isNegated ? .always : .never)
        for key in map.stages(meant: entity, stage: stage, at: nil) {
            let part = partaking(key, at: id, place: place, role: role, isNegated: isNegated)
            result = isNegated ? result.and(part) : result.or(part)
        }
        
        return result.constraints
    }
    
    /// The stage took part in the event, in the role where one is given, and holds an instant of it at which it is
    /// located at `place`; negated, it did not take part so.
    private func partaking(
        _ key: StageKey,
        at event: String,
        place: String?,
        role: CodePointString?,
        isNegated: Bool
    ) -> DefinitionalForm {
        let took = choices.truth(of: choices.participation(of: key, at: event, role: nil), isNegated: isNegated)
        let named = role.map { role in
            choices.truth(of: choices.participation(of: key, at: event, role: role), isNegated: isNegated)
        }
        guard !isNegated else {
            // To take part is to be there, so where it was then is read as well.
            choices.note(presenceOf: key, at: event)
            
            return DefinitionalForm(named.map { took.or($0) } ?? took)
        }
        
        let there = whereabouts.present(key, at: event, place: place)
        
        return DefinitionalForm(named.map { took.and($0) } ?? took).and(there)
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
