//
//  AgeReader.swift
//  Akasha
//

/// Reads an impact's `age`: the ages of each participant entry an event has after, on each side whose world holds the
/// event in the branch, and `nil` on the other.
///
/// An entry before is the one of the event before with the same entity and `stage`, matched in their order, or, where
/// the event before has fewer such entries, its entity and `stage` read at the event's start.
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
    /// In their order (`AgeChange.precedes(_:)`), equal entries once; `branch` is written in each where it is not
    /// `nil`.
    func changes(in branches: [String?]) -> [AgeChange] {
        var changes: [AgeChange] = []
        for branch in branches {
            let oldHistory = history(of: before, in: branch)
            let newHistory = history(of: after, in: branch)
            for record in after.canon.records where records?.contains(record.id) != false {
                guard let participants = record.event?.participants else { continue }
                
                let isNew = isHeld(record.id, in: after, branch: branch)
                let isOld = isHeld(record.id, in: before, branch: branch)
                let oldParticipants = before.canon.record(record.id)?.event?.participants ?? []
                for (index, participant) in participants.enumerated() {
                    let oldIndex = matchingIndex(of: index, in: participants, among: oldParticipants)
                    let oldParticipant = oldIndex.map { oldParticipants[$0] } ?? participant
                    let old = isOld
                        ? ages(in: oldHistory, event: record.id, participant: oldParticipant, index: oldIndex)
                        : nil
                    let new = isNew
                        ? ages(in: newHistory, event: record.id, participant: participant, index: index)
                        : nil
                    guard old != new else { continue }
                    
                    let change = AgeChange(
                        event: record.id,
                        entity: participant.entity,
                        stage: participant.stage,
                        old: AgeRange.json(of: old),
                        new: AgeRange.json(of: new),
                        branch: branch
                    )
                    changes.append(change)
                }
            }
        }
        
        return changes
            .sorted { $0.precedes($1) }
            .reduce(into: []) { changes, change in
                if changes.last != change {
                    changes.append(change)
                }
            }
    }
    
    // MARK: - Private
    /// The world's histories as read in its own branch that `branch` of the comparison is read in.
    private func history(of world: WorldHistory, in branch: String?) -> History {
        world.history.reading(in: world.ownBranch(branch))
    }
    
    /// Whether the world is read in `branch` and holds the event there.
    private func isHeld(_ event: String, in world: WorldHistory, branch: String?) -> Bool {
        world.isRead(in: branch) && world.canon.record(event)?.event?.holds(in: world.ownBranch(branch)) == true
    }
    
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
    
    /// Its ages at the start of the presence of the entry at `index`, or, without one, at the event's start as the
    /// question `age` reads them, in each stage the reference means over the histories in which it means it.
    private func ages(in history: History, event: String, participant: Participant, index: Int?) -> AgeRange? {
        guard let index else {
            guard let start = history.node(of: .event(event, .start)) else { return nil }
            
            let meanings = history.meanings(of: participant.entity, stage: participant.stage, at: start)
            
            return joined(meanings.compactMap { $0.held.ages(of: $0.key, at: .event(event, .start)) })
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
