//
//  AgeReader.swift
//  Akasha
//

/// Reads an impact's `age` in one branch.
///
/// An entry before is the one of the event before with the same entity and `stage`, matched in their order, or, where
/// the event before has fewer such entries, the reference of its entity and `stage` read at the event's start.
struct AgeReader {
    // MARK: - Property
    private let before: WorldHistory
    private let after: WorldHistory
    /// The records whose items are read; every record where `nil`.
    private let records: Set<String>?
    
    // MARK: - Initializer
    init(before: WorldHistory, after: WorldHistory, records: Set<String>? = nil) {
        self.before = before
        self.after = after
        self.records = records
    }
    
    // MARK: - Public
    /// In the order of the events and their entries, each entry once; `branch` is written in each where it is not
    /// `nil`.
    func changes(in branch: String?) -> [AgeChange] {
        guard after.isRead(in: branch) else { return [] }
        
        let ownBranch = after.ownBranch(branch)
        let history = after.history.reading(in: ownBranch)
        let oldHistory = before.isRead(in: branch) ? before.history.reading(in: before.ownBranch(branch)) : nil
        var changes: [AgeChange] = []
        for record in after.canon.records where records?.contains(record.id) != false {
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
                    old: AgeRange.json(of: old),
                    new: AgeRange.json(of: new),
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
    /// The index of the entry before that the entry at `index` is: the one with its entity and `stage` in the same
    /// place among such entries.
    private func matchingIndex(of index: Int, in participants: [Participant], among old: [Participant]) -> Int? {
        let participant = participants[index]
        let place = participants[..<index].filter { isAlike($0, participant) }.count
        let matches = old.indices.filter { isAlike(old[$0], participant) }
        
        return place < matches.count ? matches[place] : nil
    }
    
    private func isAlike(_ participant: Participant, _ other: Participant) -> Bool {
        participant.entity == other.entity && participant.stage == other.stage
    }
    
    /// Its ages at the start of the presence of the entry at `index`, or, without one, at the event's start, in each
    /// stage the reference means over the histories in which it means it.
    private func ages(in history: History, event: String, participant: Participant, index: Int?) -> AgeRange? {
        guard let index else {
            guard let start = history.node(of: .event(event, .start)) else { return nil }
            
            let stages = history.map.stages(meant: participant.entity, stage: participant.stage, at: event)
            
            return joined(stages.compactMap { key in
                history.holding(key, at: start)?.ages(of: key, at: .event(event, .start))
            })
        }
        
        let reference = history.reference(of: participant, at: index, in: event)
        let point: TimePoint = participant.from == nil ? .event(event, .start) : .entry(event, index: index, .start)
        
        return joined(history.meanings(of: reference).compactMap { $0.held.ages(of: $0.key, at: point) })
    }
    
    private func joined(_ ranges: [AgeRange]) -> AgeRange? {
        guard let first = ranges.first else { return nil }
        
        return ranges.dropFirst().reduce(first) { $0.joined(with: $1) }
    }
}
