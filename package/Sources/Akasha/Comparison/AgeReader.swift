//
//  AgeReader.swift
//  Akasha
//

// Reads an impact's `age` in one branch (AKASHA-1, Acceptance): every entry of the `participants` of an event the
// world after holds there whose ages at the start of its presence (AKASHA-8, Events in time) differ before and after.
//
// An entry before is the one of the event before with the same entity and `stage`, matched in their order, or, where
// the event before has fewer such entries, the reference of its entity and `stage` read at the event's start.
//
// A reference without `stage` may mean several stages; its ages are joined over those that have ages at the point,
// over every history, which holds the ages of the stage each history picks.
struct AgeReader {
    // MARK: - Property
    private let before: WorldHistory
    private let after: WorldHistory
    
    // MARK: - Initializer
    init(before: WorldHistory, after: WorldHistory) {
        self.before = before
        self.after = after
    }
    
    // MARK: - Public
    // In the order of the events and their entries, each entry once; `branch` is written in each where it is not
    // `nil`.
    func changes(in branch: String?) -> [AgeChange] {
        guard after.isRead(in: branch) else { return [] }
        
        let ownBranch = after.ownBranch(branch)
        let history = after.history.reading(in: ownBranch)
        let oldHistory = before.isRead(in: branch) ? before.history.reading(in: before.ownBranch(branch)) : nil
        var changes: [AgeChange] = []
        for record in after.canon.records {
            guard let event = record.event, event.holds(in: ownBranch) else { continue }
            
            let participants = event.participants ?? []
            let oldEvent = before.canon.record(record.id)?.event.flatMap { old in
                old.holds(in: before.ownBranch(branch)) ? old : nil
            }
            for (index, participant) in participants.enumerated() {
                let new = ages(in: history, event: record.id, participant: participant, index: index)
                var old: AgeRange?
                if let oldHistory, let oldEvent {
                    let oldParticipants = oldEvent.participants ?? []
                    let oldIndex = matchingIndex(of: index, in: participants, among: oldParticipants)
                    let oldParticipant = oldIndex.map { oldParticipants[$0] } ?? participant
                    old = ages(in: oldHistory, event: record.id, participant: oldParticipant, index: oldIndex)
                }
                guard old != new else { continue }
                
                let change = AgeChange(
                    event: record.id,
                    entity: participant.entity,
                    stage: participant.stage,
                    old: json(of: old),
                    new: json(of: new),
                    branch: branch
                )
                if !changes.contains(change) {
                    changes.append(change)
                }
            }
        }
        
        return changes
    }
    
    // MARK: - Private
    // The index of the entry before that the entry at `index` is: the one with its entity and `stage` in the same
    // place among such entries.
    private func matchingIndex(of index: Int, in participants: [Participant], among old: [Participant]) -> Int? {
        let participant = participants[index]
        let place = participants[..<index].filter { isAlike($0, participant) }.count
        let matches = old.indices.filter { isAlike(old[$0], participant) }
        
        return place < matches.count ? matches[place] : nil
    }
    
    private func isAlike(_ participant: Participant, _ other: Participant) -> Bool {
        participant.entity == other.entity && participant.stage == other.stage
    }
    
    // Its ages at the start of the presence of the entry at `index`, or, without one, at the event's start.
    private func ages(in history: History, event: String, participant: Participant, index: Int?) -> AgeRange? {
        let point: TimePoint
        if let index, participant.from != nil {
            point = .entry(event, index: index, .start)
        } else {
            point = .event(event, .start)
        }
        let stages = history.map.stages(meant: participant.entity, stage: participant.stage, at: event)
        let ranges = stages.compactMap { history.ages(of: $0, at: point) }
        guard let first = ranges.first else { return nil }
        
        return ranges.dropFirst().reduce(first) { joined, range in
            let least = joined.least.flatMap { own in range.least.map { min(own, $0) } }
            let most = joined.most.flatMap { own in range.most.map { max(own, $0) } }
            
            return AgeRange(least: least, most: most)
        }
    }
    
    private func json(of ages: AgeRange?) -> JSONValue {
        guard let ages else { return .null }
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "least", value: JSONValue(ages.least)),
            JSONMember(name: "most", value: JSONValue(ages.most))
        ]))
    }
}
