//
//  Supervaluation.swift
//  Akasha
//

// The truth of a proposition across the histories the records allow (AKASHA-2, Truth): `true` where it is true in
// every one, `false` where it is false in every one, `open` where it is true in one and false in another, and
// `undecided` where the bounded search tells none of these. It searches the records' constraints twice, once with the
// proposition's and once with its negation's: `true` where the second is left with no history, `false` where the
// first is, and `open` where both find one.
//
// Each set of constraints a proposition or its negation makes holds in every history where it holds or fails, so a
// search left with no history proves that no history has the proposition, or its negation: `true` and `false` are
// never wrong. A search cut at its limit proves nothing, and is retried over parts of the records around the
// proposition, which can only prove that none is left.
struct Supervaluation {
    // MARK: - Property
    private let reader: RecordTimeReader
    private let search: RelaxedSearch
    
    // MARK: - Initializer
    // `records` holds the constraints of each record that makes one.
    init(table: PointTable, reader: RecordTimeReader, records: [[TimeConstraint]], visitLimit: Int) {
        self.reader = reader
        self.search = RelaxedSearch(nodeCount: table.count, records: records, visitLimit: visitLimit)
    }
    
    // MARK: - Public
    // The truth in every branch: the truth each gives where they are equal; where they differ, `open` where each is
    // decided, and `undecided` otherwise, as an undecided branch may share the truth of every other. In a world without
    // branches, the truth in its one branch.
    func truth(of proposition: Proposition) -> Truth {
        let truths = Set(reader.branches.map { truth(of: proposition, in: $0) })
        guard truths.count > 1 else { return truths.first ?? .undecided }
        
        return truths.contains(.undecided) ? .undecided : .open
    }
    
    // The truth across the histories of `branch` (AKASHA-9, Histories): the proposition is read there, over the
    // readings there. `nil` is the one branch of a world without branches.
    func truth(of proposition: Proposition, in branch: String?) -> Truth {
        Truth(
            holds: search.outcome(adding: reader.constraints(of: proposition, isNegated: false, in: branch)),
            fails: search.outcome(adding: reader.constraints(of: proposition, isNegated: true, in: branch))
        )
    }
    
    // Whether some history of the records may also meet `added`, as `truth(of:in:)` searches: a search cut at its
    // limit that no part of the records decides counts as having one.
    func hasHistory(adding added: [TimeConstraint]) -> Bool {
        search.outcome(adding: added) != .empty
    }
    
    // MARK: - Private
}
