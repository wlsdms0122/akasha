//
//  Supervaluation.swift
//  Akasha
//

/// The truth of a proposition across the histories the records allow (AKASHA-2, Truth): `true` where it is true in
/// every one, `false` where it is false in every one, `open` where it is true in one and false in another, and
/// `undecided` where the bounded search tells none of these. It searches the records' constraints twice, once with the
/// proposition's and once with its negation's: `true` where the second is left with no history, `false` where the
/// first is, and `open` where both find one.
///
/// Each set of constraints a proposition or its negation makes holds in every history where it holds or fails, so a
/// search left with no history proves that no history has the proposition, or its negation: `true` and `false` are
/// never wrong. A search cut at its limit proves nothing, and is retried over parts of the records around the
/// proposition, which can only prove that none is left.
struct Supervaluation {
    // MARK: - Property
    private let reader: RecordTimeReader
    private let search: RelaxedSearch
    /// Each record that makes a constraint.
    private let records: [RecordTime]
    private let nodeCount: Int
    private let visitLimit: Int
    
    /// The ids of the records that make a constraint, in ascending code point order.
    var ids: [String] {
        records.map(\.id)
    }
    
    // MARK: - Initializer
    init(table: PointTable, reader: RecordTimeReader, records: [RecordTime], visitLimit: Int) {
        self.reader = reader
        self.search = RelaxedSearch(nodeCount: table.count, records: records.map(\.constraints), visitLimit: visitLimit)
        self.records = records
        self.nodeCount = table.count
        self.visitLimit = visitLimit
    }
    
    // MARK: - Public
    /// The truth in every branch: the truth each gives where they are equal; where they differ, `open` where each is
    /// decided, and `undecided` otherwise, as an undecided branch may share the truth of every other. In a world
    /// without branches, the truth in its one branch.
    func truth(of proposition: Proposition) -> Truth {
        let truths = Set(reader.branches.map { truth(of: proposition, in: $0) })
        guard truths.count > 1 else { return truths.first ?? .undecided }
        
        return truths.contains(.undecided) ? .undecided : .open
    }
    
    /// The truth across the histories of `branch` (AKASHA-9, Histories): the proposition is read there, over the
    /// readings there. `nil` is the one branch of a world without branches.
    func truth(of proposition: Proposition, in branch: String?) -> Truth {
        truth(of: proposition, in: branch, searching: search)
    }
    
    /// The truth across the histories of `branch` taken over the constraints of the records in `part` alone (AKASHA-6,
    /// Items). A part allows every history of the world and more, so a history found over it is not one of the world,
    /// and the truth is never `open`.
    func truth(of proposition: Proposition, in branch: String?, over part: Set<String>) -> Truth {
        let constraints = records.filter { part.contains($0.id) }.map(\.constraints)
        let search = RelaxedSearch(nodeCount: nodeCount, records: constraints, visitLimit: visitLimit)
        let truth = truth(of: proposition, in: branch, searching: search)
        
        return truth == .open ? .undecided : truth
    }
    
    /// Whether some history of the records may also meet `added`, as `truth(of:in:)` searches: a search cut at its
    /// limit that no part of the records decides counts as having one.
    func hasHistory(adding added: [TimeConstraint]) -> Bool {
        search.outcome(adding: added) != .empty
    }
    
    /// Every solution of every record's constraints with those the proposition, or its negation, makes in `branch`
    /// (AKASHA-6, Grounds); `nil` where the search leaves choices unvisited, as a side read without them may lack the
    /// proposition's constraint.
    func solutions(of proposition: Proposition, isNegated: Bool, in branch: String?) -> [DistanceMatrix]? {
        let constraints = records.flatMap(\.constraints)
        let network = TimeNetwork(nodeCount: nodeCount, constraints: constraints, visitLimit: visitLimit)
        
        return network.adding(reader.constraints(of: proposition, isNegated: isNegated, in: branch))
            .exhaustiveSolutions()
    }
    
    // MARK: - Private
    private func truth(of proposition: Proposition, in branch: String?, searching search: RelaxedSearch) -> Truth {
        Truth(
            holds: search.outcome(adding: reader.constraints(of: proposition, isNegated: false, in: branch)),
            fails: search.outcome(adding: reader.constraints(of: proposition, isNegated: true, in: branch))
        )
    }
}
