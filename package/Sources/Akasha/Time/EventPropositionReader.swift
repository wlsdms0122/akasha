//
//  EventPropositionReader.swift
//  Akasha
//

/// Reads `did` and `says` (AKASHA-2, Propositions). An event's participants and effects are recorded whole, so without
/// `stage` each is a constant of the records. With `stage` it depends on which stage each entry or effect means
/// (AKASHA-8, References to an entity), a choice each constraint reads on its own. Each is read in `branch`, where
/// both are `false` of an event that does not hold there (AKASHA-2, Truth).
///
/// Of an event with `others`, `did` of an entity none of its participant entries has is the history's choice of the
/// stages that took part, and of the roles each took part in (`ChoiceTable`). A stage may take part only where it
/// holds an instant of the event at which it is located at the event's place, so the choice holds only together with
/// such an instant, and fails freely.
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
            return [did(entity, stage: stage, event: event, role: role, isNegated: isNegated)]
            
        case let .says(entity, stage, that, event):
            return [says(entity, stage: stage, that: that, event: event, isNegated: isNegated)]
            
        default:
            return [.unknown]
        }
    }
    
    // MARK: - Private
    /// Some entry of the entity, in the role, means the stage: one alternative for each entry, each holding its
    /// presence; negated, every entry means another stage.
    private func did(
        _ entity: String?,
        stage: String?,
        event id: String,
        role: String?,
        isNegated: Bool
    ) -> TimeConstraint {
        guard let event = events[id] else { return .unknown }
        guard event.holds(in: branch) else { return constant(false, isNegated: isNegated) }
        guard let entity else { return constant(true, isNegated: isNegated) }
        
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        let participants = event.participants ?? []
        if event.hasOthers, !participants.contains(where: { $0.entity == entity }) {
            return taking(entity, stage: stage, event: id, place: event.place, role: role, isNegated: isNegated)
        }
        
        var means: [TimeConstraint] = []
        for (index, participant) in participants.enumerated() {
            guard participant.entity == entity, role == nil || participant.role == role else { continue }
            guard let stage else { return constant(true, isNegated: isNegated) }
            
            means.append(stageReader.meaning(
                StageKey(entity: entity, start: stage),
                by: entity,
                named: participant.stage,
                at: id,
                from: participant.from == nil ? start : table.node(.entry(id, index: index, .start)),
                to: participant.to == nil ? end : table.node(.entry(id, index: index, .end)),
                isHeld: true,
                isNegated: isNegated
            ))
        }
        
        return combining(means, isNegated: isNegated)
    }
    
    /// Some stage of the entity, the one `stage` names where given, took part in the event, in the role where one is
    /// given, and holds an instant of it at which it is located at `place`; negated, none of them took part so.
    private func taking(
        _ entity: String,
        stage: String?,
        event id: String,
        place: String?,
        role: String?,
        isNegated: Bool
    ) -> TimeConstraint {
        var result = isNegated ? TimeConstraint.always : .never
        for key in map.stages(meant: entity, stage: stage, at: nil) {
            let took = choices.truth(of: choices.participation(of: key, at: id, role: nil), isNegated: isNegated)
            let named = role.map { role in
                choices.truth(of: choices.participation(of: key, at: id, role: role), isNegated: isNegated)
            }
            if isNegated {
                result = result.and(named.map { took.or($0) } ?? took)
            } else {
                let present = whereabouts.present(key, at: id, place: place)
                result = result.or((named.map { took.and($0) } ?? took).and(present))
            }
        }
        
        return result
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
        
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var means: [TimeConstraint] = []
        for effect in event.effects ?? [] {
            guard case let .says(speaker, named, _, claim) = effect, speaker == entity, claim == that else { continue }
            guard let stage else { return constant(true, isNegated: isNegated) }
            
            means.append(stageReader.meaning(
                StageKey(entity: entity, start: stage),
                by: entity,
                named: named,
                at: id,
                from: start,
                to: end,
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
