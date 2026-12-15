//
//  Supervaluation.swift
//  Akasha
//

/// The truth of a proposition across the histories the records allow, from a search of the records' constraints with
/// the proposition's and one with its negation's. A search left with no history proves that no history has that side,
/// so `true` and `false` are never wrong; a search stopped at its limit proves nothing, and `RelaxedSearch` retries it
/// over subsets of the records, which can only prove that none is left. Each truth reads its propositions in a scope of
/// its own (`RecordTimeReader.scoped(_:)`).
struct Supervaluation {
    // MARK: - Property
    private let reader: RecordTimeReader
    private let search: RelaxedSearch
    /// Each record that makes a constraint.
    private let records: [RecordTime]
    private let nodeCount: Int
    
    /// The ids of the records that make a constraint, in ascending code point order.
    var ids: [String] {
        records.map(\.id)
    }
    
    /// The places of the world in the order of their numbers.
    var places: [String] {
        reader.places
    }
    
    // MARK: - Initializer
    init(table: PointTable, reader: RecordTimeReader, records: [RecordTime]) {
        self.reader = reader
        self.search = RelaxedSearch(nodeCount: table.count, records: records.map(\.constraints))
        self.records = records
        self.nodeCount = table.count
    }
    
    // MARK: - Public
    /// The numbers of the places a mover contains other than itself (`RecordTimeReader.inside(_:)`).
    func inside(_ mover: String) -> ClosedRange<Int>? {
        reader.inside(mover)
    }
    
    /// The truth in every branch: the truth each gives where they are equal; where they differ, `open` where each is
    /// decided, and `undecided` otherwise, as an undecided branch may share the truth of every other. In a world
    /// without branches, the truth in its one branch.
    func truth(of proposition: Proposition) -> Truth {
        let truths = Set(reader.branches.map { truth(of: proposition, in: $0) })
        guard truths.count > 1 else { return truths.first ?? .undecided }
        
        return truths.contains(.undecided) ? .undecided : .open
    }
    
    /// The truth across the histories of `branch`: the proposition is read there, over the readings there. `nil` is the
    /// one branch of a world without branches.
    func truth(of proposition: Proposition, in branch: String?) -> Truth {
        truth(of: proposition, in: branch, searching: search)
    }
    
    /// The truth across the histories of `branch` taken over the constraints of the records in `subset` alone. A subset
    /// allows every history of the world and more, so a history found over it is not one of the world, and the truth is
    /// never `open`.
    func truth(of proposition: Proposition, in branch: String?, over subset: Set<String>) -> Truth {
        let constraints = records.filter { subset.contains($0.id) }.map(\.constraints)
        let search = RelaxedSearch(nodeCount: nodeCount, records: constraints)
        let truth = truth(of: proposition, in: branch, searching: search)
        
        return truth == .open ? .undecided : truth
    }
    
    /// Whether a history of the records is found: every component of their network is, as a component left unconfirmed
    /// or stopped leaves every side searched beside it at most unconfirmed (`SearchOutcome(allOf:)`).
    var isFound: Bool {
        search.outcome(adding: []) == .found
    }
    
    /// Whether some history of the records may also meet `added`, as `truth(of:in:)` searches: a search stopped at its
    /// limit that no subset of the records decides counts as having one.
    func hasHistory(adding added: [TimeConstraint]) -> Bool {
        search.outcome(adding: added) != .empty
    }
    
    /// Whether some history of `branch` that also meets `added` has the two stays of the stage not failing `travel`,
    /// the search for the negation of the pair's failure: where none is left, the pair fails in every history, as a
    /// truth `true` is read (`RecordTimeReader.travelling(_:of:isNegated:in:)`).
    func outcome(
        ofPassing pair: StayPair,
        of key: StageKey,
        in branch: String?,
        adding added: [TimeConstraint]
    ) -> SearchOutcome {
        reader.scoped {
            search.outcome(adding: reader.travelling(pair, of: key, isNegated: true, in: branch) + added)
        }
    }
    
    /// Whether some history of `branch` that also meets `added` has a trip between the two stays of the stage with a
    /// travel time of at most `most`, given by `route` where one is given (`RecordTimeReader.carrying`).
    func outcome(
        ofCarrying pair: StayPair,
        of key: StageKey,
        within most: Bound,
        by route: Int?,
        in branch: String?,
        adding added: [TimeConstraint]
    ) -> SearchOutcome {
        reader.scoped {
            search.outcome(adding: reader.carrying(pair, of: key, within: most, by: route, in: branch) + added)
        }
    }
    
    /// The histories in which the proposition is true, or false where negated, in `branch`: every solution of every
    /// record's constraints with those the proposition or its negation makes, and the choices they make, those read for
    /// what no record reads numbered as the solutions number them. `nil` where the search leaves choices unvisited, as
    /// a side read without them may lack the proposition's constraint.
    func side(of proposition: Proposition, isNegated: Bool, in branch: String?) -> HistorySide? {
        let network = TimeNetwork(
            nodeCount: nodeCount,
            constraints: records.flatMap(\.constraints)
        )
        let read = reader.scoped { reader.noting(proposition, isNegated: isNegated, in: branch) }
        // A bound every placement meets gives each node a choice made a number, those no constraint reads free.
        let constraints = read.constraints + read.made.flatMap(\.nodes).map { node in
            TimeConstraint([.difference(from: node, to: node, most: Bound(0))])
        }
        let numbers = network.numbers(of: constraints)
        let side = network.adding(constraints)
        guard let solutions = side.exhaustiveSolutions() else { return nil }
        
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
        reader.scoped {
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
    }
    
    /// The truth across the histories of `branch` that one of `picks` holds, each where one of its `alternatives`, or
    /// none where it has none, and each of its `required` hold, as `truth(ofAny:with:)` reads one: a history has it
    /// where some pick holds in it, and lacks it where every pick fails in it.
    func truth(
        ofAnyOf picks: [(alternatives: [Proposition], required: [Proposition])],
        in branch: String?
    ) -> Truth {
        reader.scoped {
            var holds: [SearchOutcome] = []
            var failing: [TimeConstraint] = []
            for pick in picks {
                let held = pick.required.flatMap { reader.constraints(of: $0, isNegated: false, in: branch) }
                let alternatives = pick.alternatives.map { reader.constraints(of: $0, isNegated: false, in: branch) }
                for alternative in alternatives.isEmpty ? [[]] : alternatives {
                    holds.append(search.outcome(adding: alternative + held))
                }
                
                let fails = pick.required.map { proposition in
                    all(reader.constraints(of: proposition, isNegated: true, in: branch))
                }
                let missed = pick.alternatives.isEmpty ? [] : [all(pick.alternatives.flatMap { proposition in
                    reader.constraints(of: proposition, isNegated: true, in: branch)
                })]
                failing.append(TimeConstraint(formula: .any((missed + fails).map(\.formula))))
            }
            
            return Truth(holds: SearchOutcome(anyOf: holds), fails: search.outcome(adding: failing))
        }
    }
    
    /// The truth across the histories of `branch` that the lapse of `effect`, at `index` of the event, happens for
    /// what it stops, knowing `knowing` for a `learns` effect.
    func truth(ofLapse effect: Effect, at event: String, index: Int, knowing: Knowledge?, in branch: String?) -> Truth {
        reader.scoped {
            let read = reader.lapse(of: effect, at: event, index: index, knowing: knowing, in: branch)
            
            return Truth(holds: search.outcome(adding: read.happens), fails: search.outcome(adding: read.fails))
        }
    }
    
    /// Where the stop of `entity` in `event` is that of the stage `key`, read in `branch`.
    func stopping(_ entity: String, at event: String, as key: StageKey, in branch: String?) -> [TimeAtom] {
        reader.stopping(entity, at: event, as: key, in: branch)
    }
    
    // MARK: - Private
    /// Where every one of `constraints` holds.
    private func all(_ constraints: [TimeConstraint]) -> TimeConstraint {
        constraints.reduce(TimeConstraint.always) { all, constraint in all.and(constraint) }
    }
    
    /// Searches once with the proposition's constraints and once with its negation's: `true` where the second is left
    /// with no history, `false` where the first is, and `open` where both find one.
    private func truth(of proposition: Proposition, in branch: String?, searching search: RelaxedSearch) -> Truth {
        reader.scoped {
            Truth(
                holds: search.outcome(adding: reader.constraints(of: proposition, isNegated: false, in: branch)),
                fails: search.outcome(adding: reader.constraints(of: proposition, isNegated: true, in: branch))
            )
        }
    }
}
