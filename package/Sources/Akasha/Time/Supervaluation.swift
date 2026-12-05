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
    /// The most solutions a side lists; `nil` for the network's own limit.
    private let solutionLimit: Int?
    
    /// The ids of the records that make a constraint, in ascending code point order.
    var ids: [String] {
        records.map(\.id)
    }
    
    /// The places of the world in the order of their numbers.
    var places: [String] {
        reader.places
    }
    
    // MARK: - Initializer
    init(
        table: PointTable,
        reader: RecordTimeReader,
        records: [RecordTime],
        visitLimit: Int,
        solutionLimit: Int? = nil
    ) {
        self.reader = reader
        self.search = RelaxedSearch(nodeCount: table.count, records: records.map(\.constraints), visitLimit: visitLimit)
        self.records = records
        self.nodeCount = table.count
        self.visitLimit = visitLimit
        self.solutionLimit = solutionLimit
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
    
    /// The histories in which the proposition is true, or false where negated, in `branch` (AKASHA-6, Grounds): every
    /// solution of every record's constraints with those the proposition or its negation makes, and the choices they
    /// make, those read for what no record reads numbered as the solutions number them. `nil` where the search leaves
    /// choices unvisited, as a side read without them may lack the proposition's constraint.
    func side(of proposition: Proposition, isNegated: Bool, in branch: String?) -> HistorySide? {
        let network = TimeNetwork(
            nodeCount: nodeCount,
            constraints: records.flatMap(\.constraints),
            visitLimit: visitLimit
        )
        let read = reader.noting(proposition, isNegated: isNegated, in: branch)
        // A bound every placement meets gives each node a choice made a number, those no constraint reads free.
        let constraints = read.constraints + read.made.flatMap(\.nodes).map { node in
            TimeConstraint([.difference(from: node, to: node, most: Bound(0))])
        }
        let numbers = network.numbers(of: constraints)
        let side = network.adding(constraints)
        let solutions = solutionLimit.map { side.exhaustiveSolutions(limit: $0) } ?? side.exhaustiveSolutions()
        guard let solutions else { return nil }
        
        return HistorySide(
            network: side,
            solutions: solutions,
            choices: reader.choices(in: branch) + read.made.map { $0.renumbered { numbers[$0] ?? $0 } }
        )
    }
    
    /// The truth across the histories of `branch` of the proposition that one of `alternatives` and each of
    /// `required` hold, read as one: a history has it where one alternative and every required one hold together in
    /// it, and lacks it where every alternative fails or one required one does.
    func truth(ofAny alternatives: [Proposition], with required: [Proposition], in branch: String?) -> Truth {
        let held = required.flatMap { reader.constraints(of: $0, isNegated: false, in: branch) }
        let holds = alternatives.map { alternative in
            search.outcome(adding: reader.constraints(of: alternative, isNegated: false, in: branch) + held)
        }
        let failing = alternatives.flatMap { reader.constraints(of: $0, isNegated: true, in: branch) }
        let fails = [search.outcome(adding: failing)] + required.map { proposition in
            search.outcome(adding: reader.constraints(of: proposition, isNegated: true, in: branch))
        }
        
        return Truth(holds: SearchOutcome(anyOf: holds), fails: SearchOutcome(anyOf: fails))
    }
    
    /// Where the stop of `entity` in `event` is that of the stage `key`, read in `branch`.
    func stopping(_ entity: String, at event: String, as key: StageKey, in branch: String?) -> [TimeAtom] {
        reader.stopping(entity, at: event, as: key, in: branch)
    }
    
    // MARK: - Private
    private func truth(of proposition: Proposition, in branch: String?, searching search: RelaxedSearch) -> Truth {
        Truth(
            holds: search.outcome(adding: reader.constraints(of: proposition, isNegated: false, in: branch)),
            fails: search.outcome(adding: reader.constraints(of: proposition, isNegated: true, in: branch))
        )
    }
}
