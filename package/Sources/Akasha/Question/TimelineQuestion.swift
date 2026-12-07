//
//  TimelineQuestion.swift
//  Akasha
//

/// `timeline`: every event of the branch its `select` picks, with its range, in the order of their starts.
struct TimelineQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let list: String? = "events"
    static let input = #"{"select": <select>}, select without type"#
    static let answer = #"{"events": [{"id": <id>, "range": <range>}]}"#
    static let answerFields = [
        "events: every event select picks, in the order of their starts",
        "  id: the event",
        "  range: the event's range"
    ]
    
    private let world: WorldHistory
    private let selection: SelectionReader
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        guard let selection = Selection(input.required("select"), types: [], reader: input.reader) else { return nil }
        
        self.world = input.world
        self.selection = SelectionReader(selection, world: input.world)
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            var entries: [String: JSONValue] = [:]
            for record in world.canon.records where record.event != nil {
                let picked = selection.truth(of: nil, resting: [record.id], in: branch)
                guard picked != .false else { continue }
                
                entries[record.id] = entry(of: record.id, picked: picked)
            }
            let events = ordered(Array(entries.keys)).compactMap { entries[$0] }
            
            return [JSONMember(name: "events", value: .array(events))]
        }
    }
    
    // MARK: - Private
    /// The events in a topological order of the order of their starts (`History.startsBefore`), the least id in
    /// ascending code point order first where more than one may come next.
    private func ordered(_ events: [String]) -> [String] {
        let sorted = events.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        var successors = Array(repeating: [Int](), count: sorted.count)
        var waiting = Array(repeating: 0, count: sorted.count)
        for (index, first) in sorted.enumerated() {
            for (other, second) in sorted.enumerated() where index != other {
                guard world.history.startsBefore(first, second) else { continue }
                
                successors[index].append(other)
                waiting[other] += 1
            }
        }
        
        var isListed = Array(repeating: false, count: sorted.count)
        var listed: [String] = []
        while listed.count < sorted.count {
            // Where every event left waits on another, the least id left comes next, so each event is listed once.
            let free = sorted.indices.first { !isListed[$0] && waiting[$0] == 0 }
            guard let next = free ?? sorted.indices.first(where: { !isListed[$0] }) else { break }
            
            isListed[next] = true
            listed.append(sorted[next])
            for successor in successors[next] {
                waiting[successor] -= 1
            }
        }
        
        return listed
    }
    
    /// The event's range: `earliest` its start's, `latest` its end's.
    private func entry(of event: String, picked: Truth) -> JSONValue {
        let start = world.history.timeRange(of: .event(event, .start))
        let end = world.history.timeRange(of: .event(event, .end))
        let range = TimeRange(earliest: start.earliest, latest: end.latest)
        
        return selection.entry(
            [JSONMember(name: "id", value: .string(event)), JSONMember(name: "range", value: range.json)],
            picked: picked
        )
    }
}
