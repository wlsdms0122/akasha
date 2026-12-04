//
//  Supervaluation.swift
//  Akasha
//

// The truth of a proposition across the histories the records allow (AKASHA-2, Truth): `true` where it is true in
// every one, `false` where it is false in every one, and `open` otherwise. It searches the records' constraints twice,
// once with the proposition's and once with its negation's: `true` where only the first has a history, `false` where
// only the second has, and `open` where both have or neither has.
//
// Each set of constraints a proposition or its negation makes holds in every history where it holds or fails, and a
// search that stops at its limit counts as having a history. So a search with no history proves that no history
// has the proposition, or its negation: `true` and `false` are never wrong, and `open` is the answer where the
// constraints cannot tell, as where a negation adds nothing.
struct Supervaluation {
    // MARK: - Property
    private let table: PointTable
    private let reader: RecordTimeReader
    private let constraints: [TimeConstraint]
    
    // MARK: - Initializer
    init(table: PointTable, reader: RecordTimeReader, constraints: [TimeConstraint]) {
        self.table = table
        self.reader = reader
        self.constraints = constraints
    }
    
    // MARK: - Public
    // The truth in every branch: `true` or `false` where it is so in each, and `open` otherwise. In a world without
    // branches, the truth in its one branch.
    func truth(of proposition: Proposition) -> Truth {
        let truths = Set(reader.branches.map { truth(of: proposition, in: $0) })
        
        return truths.count == 1 ? truths.first ?? .open : .open
    }
    
    // The truth across the histories of `branch` (AKASHA-9, Histories): the proposition is read there, over the
    // readings there. `nil` is the one branch of a world without branches.
    func truth(of proposition: Proposition, in branch: String?) -> Truth {
        let holds = hasHistory(with: reader.constraints(of: proposition, isNegated: false, in: branch))
        let fails = hasHistory(with: reader.constraints(of: proposition, isNegated: true, in: branch))
        switch (holds, fails) {
        case (true, false):
            return .true
            
        case (false, true):
            return .false
            
        default:
            return .open
        }
    }
    
    // Whether some history of the records also meets `added`, as `truth(of:in:)` searches: a search that stops at its
    // limit counts as having one.
    func hasHistory(adding added: [TimeConstraint]) -> Bool {
        hasHistory(with: added)
    }
    
    // MARK: - Private
    // The proposition's constraints may add nodes, so the network counts them after they are read.
    private func hasHistory(with added: [TimeConstraint]) -> Bool {
        TimeNetwork(nodeCount: table.count, constraints: constraints + added).hasHistory
    }
}
