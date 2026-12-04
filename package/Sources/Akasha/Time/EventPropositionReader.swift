//
//  EventPropositionReader.swift
//  Akasha
//

// Reads `did` and `says` (AKASHA-2, Propositions). An event's participants and effects are recorded whole, so without
// `stage` each is a constant of the records. With `stage` it depends on which stage each entry or effect means
// (AKASHA-8, References to an entity), a choice each constraint reads on its own. Each is read in `branch`, where
// both are `false` of an event that does not hold there (AKASHA-2, Truth).
struct EventPropositionReader {
    // MARK: - Property
    private let events: [String: Event]
    private let branch: String?
    private let stageReader: StageTimeReader
    private let table: PointTable
    
    // MARK: - Initializer
    init(canon: Canon, branch: String?, stageReader: StageTimeReader, table: PointTable) {
        var events: [String: Event] = [:]
        for record in canon.records {
            if let event = record.event {
                events[record.id] = event
            }
        }
        
        self.events = events
        self.branch = branch
        self.stageReader = stageReader
        self.table = table
    }
    
    // MARK: - Public
    // The constraint the proposition makes, or its negation; none where it is not read.
    func constraints(of proposition: Proposition, isNegated: Bool) -> [TimeConstraint] {
        let constraint: TimeConstraint?
        switch proposition {
        case let .did(entity, stage, event, role):
            constraint = did(entity, stage: stage, event: event, role: role, isNegated: isNegated)
            
        case let .says(entity, stage, that, event):
            constraint = says(entity, stage: stage, that: that, event: event, isNegated: isNegated)
            
        default:
            constraint = nil
        }
        
        return constraint.map { [$0] } ?? []
    }
    
    // MARK: - Private
    // Some entry of the entity, in the role, means the stage: one alternative for each entry, each holding its
    // presence; negated, every entry means another stage.
    private func did(
        _ entity: String?,
        stage: String?,
        event id: String,
        role: String?,
        isNegated: Bool
    ) -> TimeConstraint? {
        guard let event = events[id] else { return nil }
        guard event.holds(in: branch) else { return constant(false, isNegated: isNegated) }
        guard let entity else { return constant(true, isNegated: isNegated) }
        
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var means: [TimeConstraint?] = []
        for (index, participant) in (event.participants ?? []).enumerated() {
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
    
    // Some `says` effect of the entity whose claim is equal to `that` means the stage, holding the event.
    private func says(
        _ entity: String,
        stage: String?,
        that: Proposition,
        event id: String,
        isNegated: Bool
    ) -> TimeConstraint? {
        guard let event = events[id] else { return nil }
        guard event.holds(in: branch) else { return constant(false, isNegated: isNegated) }
        
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var means: [TimeConstraint?] = []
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
    
    // Some of them, or, negated, all of their negations; none where one is not read or they are too many.
    private func combining(_ means: [TimeConstraint?], isNegated: Bool) -> TimeConstraint? {
        var result: TimeConstraint = isNegated ? .always : .never
        for mean in means {
            guard let mean, let joined = isNegated ? result.and(mean) : result.or(mean) else { return nil }
            
            result = joined
        }
        
        return result
    }
    
    private func constant(_ holds: Bool, isNegated: Bool) -> TimeConstraint {
        holds != isNegated ? .always : .never
    }
}
