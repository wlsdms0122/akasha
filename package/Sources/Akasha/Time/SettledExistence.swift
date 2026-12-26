//
//  SettledExistence.swift
//  Akasha
//

/// Whether a place exists over a span of instants in every history of the records, which a question's reading takes as
/// settled where a search proves it: such a reading is as true in each of those histories as the one it stands for.
/// Nothing is settled while the records themselves are read, as a refusal reads some of them without the others. A
/// class, as every reader of one world shares it.
final class SettledExistence {
    // MARK: - Property
    /// Whether some history of every record may meet the constraints; `nil` where nothing is settled.
    private var mayMeet: (([TimeConstraint]) -> Bool)?
    /// By instant, what places it where no record does.
    private var placed: [Int: TimeConstraint] = [:]
    /// By branch, place and the first and last instant, what was found.
    private var known: [String?: [String: [[Int]: Bool]]] = [:]
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// Notes what places the instant `node`, one a reading makes.
    func place(_ node: Int, by atoms: [TimeAtom]) {
        guard !atoms.isEmpty else { return }
        
        placed[node] = TimeConstraint(atoms)
    }
    
    /// What places those of the nodes that a reading makes.
    func placements(of nodes: [Int]) -> [TimeConstraint] {
        Set(nodes).sorted().compactMap { placed[$0] }
    }
    
    /// Whether `place` surely exists from `start` to `end`, where `held` gives where it does; `false` where that is not
    /// proven.
    func isSure(
        _ place: String,
        from start: Int,
        to end: Int,
        in branch: String?,
        where held: TimeConstraint
    ) -> Bool {
        guard let mayMeet else { return false }
        
        if let found = known[branch]?[place]?[[start, end]] {
            return found
        }
        
        let isSure = !mayMeet([held.negation()] + Set([start, end]).sorted().compactMap { placed[$0] })
        known[branch, default: [:]][place, default: [:]][[start, end]] = isSure
        
        return isSure
    }
    
    /// What `read` gives, read with what `mayMeet`, a search of every record, rules out taken as settled, or with
    /// nothing where it is `nil`.
    func settled<Result>(
        by mayMeet: (([TimeConstraint]) -> Bool)?,
        _ read: () throws -> Result
    ) rethrows -> Result {
        let outer = self.mayMeet
        defer { self.mayMeet = outer }
        self.mayMeet = mayMeet
        
        return try read()
    }
    
    // MARK: - Private
}
