//
//  TruthReader.swift
//  Akasha
//

/// Reads an impact's `truth`: every claim and statement whose truth differs before and after a batch, that is new, or
/// that is gone, in each branch. A claim is read in each branch its event holds in, and compared by its name with the
/// claim that holds the name on the other side. A statement is `true` in each branch it holds in, as every history
/// makes it so.
struct TruthReader {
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
    /// By the claim's name or the statement's id, then by branch; `branch` is written in each where it is not `nil`.
    func changes(in branches: [String?]) -> [TruthChange] {
        // By world, before at 0, and by the own branch read, as a world without branches is read once for every
        // branch of the other.
        var read: [[String?: [String: (TruthSubject, Truth)]]] = [[:], [:]]
        var changes: [TruthChange] = []
        for branch in branches {
            var sides: [[String: (TruthSubject, Truth)]] = []
            for (index, world) in [before, after].enumerated() {
                guard world.isRead(in: branch) else {
                    sides.append([:])
                    continue
                }
                
                let ownBranch = world.ownBranch(branch)
                let truths = read[index][ownBranch] ?? self.truths(in: world, branch: ownBranch)
                read[index][ownBranch] = truths
                sides.append(truths)
            }
            let names = Set(sides[0].keys).union(sides[1].keys)
            for name in names {
                let old = sides[0][name]
                let new = sides[1][name]
                guard let subject = new?.0 ?? old?.0, old?.1 != new?.1 else { continue }
                
                let change = TruthChange(subject: subject, old: old?.1.rawValue, new: new?.1.rawValue, branch: branch)
                changes.append(change)
            }
        }
        
        return changes.sorted { lhs, rhs in
            guard lhs.subject.name.utf8.elementsEqual(rhs.subject.name.utf8) else {
                return lhs.subject.name.utf8.lexicographicallyPrecedes(rhs.subject.name.utf8)
            }
            
            return (lhs.branch ?? "").utf8.lexicographicallyPrecedes((rhs.branch ?? "").utf8)
        }
    }
    
    // MARK: - Private
    /// By name, each claim of an event and each statement that holds in `branch`, with its truth there.
    private func truths(in world: WorldHistory, branch: String?) -> [String: (TruthSubject, Truth)] {
        var truths: [String: (TruthSubject, Truth)] = [:]
        for record in world.canon.records where records?.contains(record.id) != false {
            if let statement = record.statement, statement.holds(in: branch) {
                truths[record.id] = (.statement(record.id), .true)
            }
            guard let event = record.event, event.holds(in: branch) else { continue }
            
            for (index, effect) in (event.effects ?? []).enumerated() {
                let claim: Proposition
                switch effect {
                case let .says(_, _, _, said):
                    claim = said
                    
                case let .believes(_, _, believed, ends, _) where !ends:
                    claim = believed
                    
                default:
                    continue
                }
                
                let name = "\(record.id)/\(index)"
                truths[name] = (.claim(name), world.supervaluation.truth(of: claim, in: branch))
            }
        }
        
        return truths
    }
}
