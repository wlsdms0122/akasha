//
//  Supervaluation.swift
//  Akasha
//

/// The truth of a proposition across the histories the records allow, from a search of the records' constraints with
/// the proposition's and one with its negation's. A search left with no history proves that no history has that side,
/// so `true` and `false` are never wrong; a search stopped at its limit proves nothing, and `RelaxedSearch` retries it
/// over subsets of the records, which can only prove that none is left. Each side of a truth is read in a scope of its
/// own (`RecordTimeReader.scoped(_:)`).
struct Supervaluation {
    // MARK: - Property
    private let reader: RecordTimeReader
    private let search: RelaxedSearch
    /// What closes the readings the records leave open, where no question asks for them (`DeferredReadings`).
    private let closing: [String?: [TimeConstraint]]
    /// Each record that makes a constraint.
    private let records: [RecordTime]
    private let nodeCount: Int
    /// The search for a history of the records.
    private let memo = SearchMemo()
    /// The world's nodes, which number the nodes a reading makes as every reader numbers them.
    private let table: PointTable
    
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
        self.search = RelaxedSearch(nodeCount: table.count, records: records)
        self.closing = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0.closing) })
        self.records = records
        self.nodeCount = table.count
        self.table = table
    }
    
    // MARK: - Public
    /// The runs of numbers of the places a mover contains whatever moves (`RecordTimeReader.contained(by:)`).
    func contained(by mover: String) -> [ClosedRange<Int>] {
        reader.contained(by: mover)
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
        let search = RelaxedSearch(
            nodeCount: nodeCount,
            records: records.filter { subset.contains($0.id) },
            leftOut: records.filter { !subset.contains($0.id) }
        )
        let truth = truth(of: proposition, in: branch, searching: search, isWhole: false)
        
        return truth == .open ? .undecided : truth
    }
    
    /// Whether a history of the records is found: every component of their network is, as a component left unconfirmed
    /// or stopped leaves every side searched beside it at most unconfirmed (`SearchOutcome(allOf:)`).
    var isFound: Bool {
        memo.outcome(under: .current) { search.outcome(adding: closing) } == .found
    }
    
    /// Whether some history of the records may also meet `added`, as `truth(of:in:)` searches: a search stopped at its
    /// limit that no subset of the records decides counts as having one.
    func hasHistory(adding added: [TimeConstraint]) -> Bool {
        outcome(adding: added) != .empty
    }
    
    /// Whether some history of `branch` has the two stays of the stage not failing `travel`, the search for the
    /// negation of the pair's failure: where none is left, the pair fails in every history, as a truth `true` is read
    /// (`RecordTimeReader.travelling(_:of:isNegated:in:)`).
    func outcome(ofPassing pair: StayPair, of key: StageKey, in branch: String?) -> SearchOutcome {
        scoped { outcome(adding: reader.travelling(pair, of: key, isNegated: true, in: branch)) }
    }
    
    /// What `read` gives for the constraints under which the two stays of the stage do not fail `travel` in a history
    /// of `branch`, read while the reading's entries stand.
    func passing<Value>(
        _ pair: StayPair,
        of key: StageKey,
        in branch: String?,
        reading read: ([TimeConstraint]) -> Value
    ) -> Value {
        scoped {
            let constraints = reader.travelling(pair, of: key, isNegated: true, in: branch)
            
            return read(constraints + reader.deferredConstraints())
        }
    }
    
    /// Whether some history of `branch` that also meets `added` has the two stays of the stage fail `travel`.
    func outcome(
        ofFailing pair: StayPair,
        of key: StageKey,
        in branch: String?,
        adding added: [TimeConstraint]
    ) -> SearchOutcome {
        scoped {
            outcome(adding: reader.travelling(pair, of: key, isNegated: false, in: branch) + added)
        }
    }
    
    /// Whether some history of `branch` has the stay put the entity in `place` at `moment`, the reference to it meaning
    /// the stay's stage `key` there (`RecordTimeReader.putting(_:of:stage:in:at:in:)`).
    func outcome(
        ofPutting stay: Whereabout,
        of key: StageKey,
        stage: String?,
        in place: String,
        at moment: Moment,
        in branch: String?
    ) -> SearchOutcome {
        scoped {
            outcome(adding: reader.putting(stay, of: key, stage: stage, in: place, at: moment, in: branch))
        }
    }
    
    /// The places that contain the stay's place other than itself at each instant of the stay in every history of
    /// `branch`, and those that may at some instant of some.
    func containers(of stay: Whereabout, in branch: String?) -> (fixed: [String], moving: [String]) {
        scoped { reader.containers(of: stay, in: branch) }
    }
    
    /// Whether some history of `branch` has each of the propositions false.
    func outcome(ofFailing propositions: [Proposition], in branch: String?) -> SearchOutcome {
        scoped {
            outcome(adding: propositions.flatMap { reader.constraints(of: $0, isNegated: true, in: branch) })
        }
    }
    
    /// Whether some history of `branch` has the trip between the two stays of the stage need no route
    /// (`RecordTimeReader.explaining(_:of:in:)`).
    func outcome(ofExplaining pair: StayPair, of key: StageKey, in branch: String?) -> SearchOutcome {
        scoped { outcome(adding: reader.explaining(pair, of: key, in: branch)) }
    }
    
    /// Whether some history of `branch` has a trip between the two stays of the stage with a travel time of at most
    /// `most`, given by `route` where one is given (`RecordTimeReader.carrying`).
    func outcome(
        ofCarrying pair: StayPair,
        of key: StageKey,
        within most: Bound,
        by route: Int?,
        in branch: String?
    ) -> SearchOutcome {
        scoped {
            outcome(adding: reader.carrying(pair, of: key, within: most, by: route, in: branch))
        }
    }
    
    /// What `read` gives over the histories in which the proposition is true, or false where negated, in `branch`: the
    /// solutions of every record's constraints with those of that side, the choices the records read in `branch`, and
    /// those the proposition or its negation reads in any branch, the same on both sides. `read` reads them while the
    /// reading's entries inside lived stretches stand, and the nodes the reading makes keep the table's numbers, as
    /// those entries name them so.
    func side<Value>(
        of proposition: Proposition,
        isNegated: Bool,
        in branch: String?,
        reading read: (HistorySide) throws -> Value
    ) throws -> Value {
        try scoped(isExhaustive: true) {
            let (constraints, choices) = reader.side(of: proposition, isNegated: isNegated, in: branch)
            let network = TimeNetwork(nodeCount: table.count, constraints: records.flatMap(\.constraints))
            // A bound every placement meets gives each node a choice made a number, those no constraint reads free.
            let numbered = choices.flatMap(\.choice.nodes).map { node in
                TimeConstraint([.difference(from: node, to: node, most: Bound(0))])
            }
            let side = network.adding(constraints + numbered)
            
            return try read(HistorySide(network: side, solutions: side.solutions(), choices: choices))
        }
    }
    
    /// The truth across the histories of `branch` of the proposition that one of `alternatives` and each of
    /// `required` hold, read as one: a history has it where one alternative and every required one hold together in
    /// it, and lacks it where every alternative fails or one required one does.
    func truth(ofAny alternatives: [Proposition], with required: [Proposition], in branch: String?) -> Truth {
        scoped {
            let held = required.flatMap { reader.constraints(of: $0, isNegated: false, in: branch) }
            let holds = alternatives.map { alternative in
                outcome(adding: reader.constraints(of: alternative, isNegated: false, in: branch) + held)
            }
            let failing = alternatives.flatMap { reader.constraints(of: $0, isNegated: true, in: branch) }
            let fails = [outcome(adding: failing)] + required.map { proposition in
                outcome(adding: reader.constraints(of: proposition, isNegated: true, in: branch))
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
        scoped {
            var holds: [SearchOutcome] = []
            var failing: [TimeConstraint] = []
            for pick in picks {
                let held = pick.required.flatMap { reader.constraints(of: $0, isNegated: false, in: branch) }
                let alternatives = pick.alternatives.map { reader.constraints(of: $0, isNegated: false, in: branch) }
                for alternative in alternatives.isEmpty ? [[]] : alternatives {
                    holds.append(outcome(adding: alternative + held))
                }
                
                // Each side's constraints combine under the disjunction; their definitions hold beside it.
                let fails = pick.required.map { proposition in
                    DefinitionalForm(conjunction: reader.constraints(of: proposition, isNegated: true, in: branch))
                }
                let missed = pick.alternatives.isEmpty ? [] : [DefinitionalForm(conjunction: pick.alternatives.flatMap {
                    reader.constraints(of: $0, isNegated: true, in: branch)
                })]
                failing += (missed + fails).reduce(DefinitionalForm(.never)) { $0.or($1) }.constraints
            }
            
            return Truth(holds: SearchOutcome(anyOf: holds), fails: outcome(adding: failing))
        }
    }
    
    /// The truth across the histories of `branch` that the lapse of `effect`, at `index` of the event, happens for
    /// what it stops, knowing `knowing` for a `learns` effect.
    func truth(ofLapse effect: Effect, at event: String, index: Int, knowing: Knowledge?, in branch: String?) -> Truth {
        scoped {
            let read = reader.lapse(of: effect, at: event, index: index, knowing: knowing, in: branch)
            
            return Truth(holds: outcome(adding: read.happens), fails: outcome(adding: read.fails))
        }
    }
    
    /// Whether some history of `branch` has a stop in the event `stop` give up the claim of the `believes` effect at
    /// `index` of the event (`RecordTimeReader.endings(of:at:index:in:branch:)`).
    func outcome(
        ofEnding effect: Effect,
        at event: String,
        index: Int,
        in stop: String,
        branch: String?
    ) -> SearchOutcome {
        scoped {
            var outcomes: [SearchOutcome] = []
            for ending in reader.endings(of: effect, at: event, index: index, in: stop, branch: branch) {
                // The order alone leaves most cases with no history, sooner than all of the case does.
                guard outcome(adding: Array(ending.prefix(1))) != .empty else { continue }
                
                outcomes.append(outcome(adding: ending))
                guard outcomes.last != .found else { break }
            }
            
            return SearchOutcome(anyOf: outcomes)
        }
    }
    
    /// Whether the `tells` or `uses` way at `field` of the event is there in some history of `branch`, and no one
    /// source of the entity knowing `knowledge` gives a knowing that goes on to it in each of them
    /// (`RecordTimeReader.needsSource`). A search that proves nothing counts as leaving a history.
    func needsSource(
        _ knowledge: Knowledge,
        by entity: String,
        stage: String?,
        at event: String,
        field: JSONPointer,
        selector: EventSelector?,
        in branch: String?
    ) -> Bool {
        scoped {
            reader.needsSource(
                knowledge,
                by: entity,
                stage: stage,
                at: event,
                field: field,
                selector: selector,
                in: branch,
                isLeft: hasHistory(adding:)
            )
        }
    }
    
    /// Where the stop is that of the stage `key`, read in `branch`.
    func stopping(_ stop: StageStop, as key: StageKey, in branch: String?) -> TimeConstraint {
        reader.stopping(stop, as: key, in: branch)
    }
    
    /// Where the position of the stage says where it is at the anchor, read in `branch`, with what binds it there
    /// (`RecordTimeReader.givingPosition(of:at:in:)`).
    func givingPosition(of key: StageKey, at anchor: Anchor, in branch: String?) -> [TimeConstraint] {
        reader.givingPosition(of: key, at: anchor, in: branch)
    }
    
    /// Where the stage took part in the event, in `role` where one is given, or where it did not, read in `branch`.
    func partaking(
        _ key: StageKey,
        at event: String,
        role: CodePointString?,
        isNegated: Bool,
        in branch: String?
    ) -> [TimeConstraint] {
        reader.partaking(key, at: event, role: role, isNegated: isNegated, in: branch)
    }
    
    /// Where the histories of the instant's branch give it as one at which the entity came to know what is known
    /// through no recorded way.
    func coming(
        to knowledge: Knowledge,
        by entity: String,
        at instant: UnrecordedInstant
    ) -> TimeConstraint {
        reader.coming(to: knowledge, by: entity, at: instant)
    }
    
    /// Where the histories of the instant's branch give it as one at which the entity came to believe the proposition
    /// through no recorded way.
    func coming(
        believing proposition: Proposition,
        by entity: String,
        at instant: UnrecordedInstant
    ) -> TimeConstraint {
        reader.coming(believing: proposition, by: entity, at: instant)
    }
    
    // MARK: - Private
    /// What `read` gives in a scope of its own, with what every history of the records meets taken as settled where
    /// `isWhole`, as it is not where only some of the records are searched. With `isExhaustive`, no reading of a
    /// position is left out, as where it matters which histories are left and not whether one is.
    private func scoped<Result>(
        isWhole: Bool = true,
        isExhaustive: Bool = false,
        _ read: () throws -> Result
    ) rethrows -> Result {
        try reader.scoped(
            settledBy: isWhole
                ? { search.outcome(adding: closing.merging([nil: $0], uniquingKeysWith: +)) != .empty }
                : nil,
            isExhaustive: isExhaustive,
            read
        )
    }
    
    /// What a search finds with what the scope read added, and the readings it asks for (`DeferredReadings`): by
    /// `search` where only some of the records are searched.
    private func outcome(adding added: [TimeConstraint], by search: RelaxedSearch? = nil) -> SearchOutcome {
        let search = search ?? self.search
        let question: [String?: [TimeConstraint]] = [nil: added]
        
        return reader.outcome { deferred in
            search.outcome(adding: question.merging(deferred, uniquingKeysWith: +))
        } witnessedBy: { deferred in
            search.witness(adding: question.merging(deferred, uniquingKeysWith: +))
        }
    }
    
    /// Searches with the constraints of the proposition's negation, and then with its own: `true` where the first is
    /// left with no history, `false` where the second is, and `open` where both find one.
    private func truth(
        of proposition: Proposition,
        in branch: String?,
        searching search: RelaxedSearch,
        isWhole: Bool = true
    ) -> Truth {
        // Each side in a scope of its own, so that neither search reads what the other asks for (`DeferredReadings`).
        func outcome(isNegated: Bool) -> SearchOutcome {
            scoped(isWhole: isWhole) {
                self.outcome(adding: reader.constraints(of: proposition, isNegated: isNegated, in: branch), by: search)
            }
        }
        // First the side most propositions are left without: where there is a history and none has it fail, it holds.
        let fails = outcome(isNegated: true)
        guard fails != .empty || !isFound else { return .true }
        
        return Truth(holds: outcome(isNegated: false), fails: fails)
    }
}
