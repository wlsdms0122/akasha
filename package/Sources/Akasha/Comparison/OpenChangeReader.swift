//
//  OpenChangeReader.swift
//  Akasha
//

/// Reads an impact's `open`: in each branch, every open question of one world that no question of the other world, read
/// in the same branch, has the same kind and key as, `"opened"` where it is the world after's and `"closed"` where it
/// is the world before's. A branch only one world is read in is compared with nothing. Entries are in the order open
/// questions are listed in, then by branch.
struct OpenChangeReader {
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
    /// `branch` is written in each entry where it is not `nil`.
    func changes(in branches: [String?]) -> [OpenChange] {
        // By world, before at 0, and by the own branch read, as a world without branches is read once for every
        // branch of the other.
        var read: [[String?: [OpenQuestionEntry]]] = [[:], [:]]
        var changes: [(entry: OpenQuestionEntry, change: OpenChange)] = []
        for branch in branches {
            var sides: [[OpenQuestionEntry]] = []
            for (index, world) in [before, after].enumerated() {
                guard world.isRead(in: branch) else {
                    sides.append([])
                    continue
                }
                
                let own = world.ownBranch(branch)
                let questions = read[index][own]
                    ?? OpenQuestionReader(world: world, records: records).questions(in: own)
                read[index][own] = questions
                sides.append(questions)
            }
            for (entries, others, change) in [(sides[1], sides[0], "opened"), (sides[0], sides[1], "closed")] {
                for entry in entries where !others.contains(where: { $0.isSame(as: entry) }) {
                    let open = OpenChange(question: entry.json, change: change, branch: branch)
                    changes.append((entry: entry, change: open))
                }
            }
        }
        
        return changes.sorted { first, second in
            guard first.entry.isSame(as: second.entry) else { return first.entry.precedes(second.entry) }
            
            return (first.change.branch ?? "").utf8.lexicographicallyPrecedes((second.change.branch ?? "").utf8)
        }.map(\.change)
    }
    
    // MARK: - Private
}
