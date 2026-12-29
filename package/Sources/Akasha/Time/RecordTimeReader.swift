//
//  RecordTimeReader.swift
//  Akasha
//

/// Reads the time constraints a record makes: an event's points, the stages and places it refers to, each lapse, its
/// `learns` effects and `uses` entries and the windows of the recurrence it is an occurrence of, a calendar's starts,
/// a recurrence's first point, and a statement's proposition. A `believes` effect adds only its lapse.
struct RecordTimeReader {
    // MARK: - Property
    /// The kinds of effect a time refusal quotes; one of another kind is quoted where it holds `lasts`.
    private static let quotedEffects = ["exists", "location", "learns"]
    
    /// Every branch of the world in ascending code point order, or `nil` alone in a world without branches.
    let branches: [String?]
    
    private let table: PointTable
    private let reader: TimeFormReader
    private let choices: ChoiceTable
    private let containment: PlaceContainment
    private let stays: StayTable
    private let map: StageMap
    private let recurrences: RecurrenceReader
    /// The point whose own event's `time`, `duration` and `end` place it no longer, as `fit` asks.
    private let released: TimePoint?
    /// By branch, the readers that read in it.
    private let stageReaders: [String?: StageTimeReader]
    private let eventReaders: [String?: EventPropositionReader]
    private let fluentReaders: [String?: FluentTimeReader]
    private let whereaboutsReaders: [String?: WhereaboutsReader]
    private let knowledgeReaders: [String?: KnowledgeReader]
    private let settled = SettledExistence()
    /// The positions every reading reads, in every branch.
    private let book: PositionBook
    private let deferred: DeferredReadings
    private let containerLog = ContainerLog()
    
    /// The places of the world in the order of their numbers (`PlaceContainment`).
    var places: [String] {
        containment.places
    }
    
    // MARK: - Initializer
    init(
        canon: Canon,
        table: PointTable,
        reader: TimeFormReader,
        map: StageMap,
        choices: ChoiceTable,
        stays: StayTable,
        travel: TravelTime,
        containment: PlaceContainment,
        released: TimePoint? = nil
    ) {
        var stageReaders: [String?: StageTimeReader] = [:]
        var eventReaders: [String?: EventPropositionReader] = [:]
        var fluentReaders: [String?: FluentTimeReader] = [:]
        var whereaboutsReaders: [String?: WhereaboutsReader] = [:]
        var knowledgeReaders: [String?: KnowledgeReader] = [:]
        let book = PositionBook(choices: choices, table: table, containment: containment)
        let deferred = DeferredReadings(containment: containment, table: table) { read in
            choices.scoped { book.scoped { map.scoped(read) } }
        }
        let order = TellingOrder(canon: canon, map: map, table: table)
        for branch in map.branches {
            let branchMap = map.reading(in: branch)
            let branchChoices = choices.reading(in: branch)
            let stageReader = StageTimeReader(
                map: branchMap,
                table: table,
                reader: reader,
                containment: containment
            )
            let whereaboutsReader = WhereaboutsReader(
                stays: stays,
                map: branchMap,
                stageReader: stageReader,
                containment: containment,
                travel: travel.reading(in: branch),
                choices: branchChoices,
                reader: reader,
                table: table,
                book: book,
                deferred: deferred,
                settled: settled
            )
            stageReaders[branch] = stageReader
            fluentReaders[branch] = FluentTimeReader(
                canon: canon,
                stageReader: stageReader,
                reader: reader,
                map: branchMap,
                choices: branchChoices,
                table: table
            )
            whereaboutsReaders[branch] = whereaboutsReader
            knowledgeReaders[branch] = KnowledgeReader(
                canon: canon,
                stageReader: stageReader,
                map: branchMap,
                choices: branchChoices,
                table: table,
                reader: reader,
                whereabouts: whereaboutsReader,
                containment: containment,
                order: order
            )
        }
        for (branch, stageReader) in stageReaders {
            eventReaders[branch] = EventPropositionReader(
                canon: canon,
                branch: branch,
                stageReader: stageReader,
                map: map.reading(in: branch),
                choices: choices.reading(in: branch),
                whereabouts: whereaboutsReaders,
                table: table
            )
        }
        
        self.branches = map.branches
        self.table = table
        self.reader = reader
        self.choices = choices
        self.containment = containment
        self.stays = stays
        self.map = map
        self.recurrences = RecurrenceReader(canon: canon, table: table, reader: reader)
        self.released = released
        self.stageReaders = stageReaders
        self.eventReaders = eventReaders
        self.fluentReaders = fluentReaders
        self.whereaboutsReaders = whereaboutsReaders
        self.knowledgeReaders = knowledgeReaders
        self.book = book
        self.deferred = deferred
    }
    
    // MARK: - Public
    /// The runs of numbers of the places a mover contains with no other mover between, itself among them: a position of
    /// the mover there is read as in no place (`ContainmentReader.position(_:in:excluding:isNegated:)`). None for a
    /// place that is not a mover.
    func contained(by mover: String) -> [ClosedRange<Int>] {
        containment.movers.contains(mover) ? containment.fixedRuns(of: mover) : []
    }
    
    /// The points and constraints of each record that has any, each read through the stops (`StageMap.reading(_:)`),
    /// with the readings the records put off and ask for themselves (`DeferredReadings.settle()`), and what closes the
    /// others in the histories of them all. The choices read are those the records read (`ChoiceTable.choices`).
    func read(_ records: [CanonRecord]) -> [RecordTime] {
        choices.recording { times(of: records) }
    }
    
    /// The same records, closed in the histories of any of them, as a refusal reads some without the others.
    func closing(_ records: [RecordTime]) -> [RecordTime] {
        let closing = deferred.closing(isWhole: false)
        
        return records.map { record in
            record.closed(by: (closing[record.id] ?? []).map { $0.map(map.reading) })
        }
    }
    
    /// The constraints of the readings put off that what is read in the scope asks for, and every other closed, to
    /// hold beside what it read (`DeferredReadings`), with what the readings took as settled (`SettledExistence`).
    func deferredConstraints() -> [TimeConstraint] {
        let constraints = deferred.constraints.sorted { ($0.key ?? "") < ($1.key ?? "") }.flatMap(\.value)
        
        return constraints.map(map.reading) + settled.facts
    }
    
    /// What `search` finds with the constraints of the readings put off that what is read in the scope asks for, by the
    /// record they are read for, read as far as the search needs them (`DeferredReadings.outcome(of:witnessedBy:)`),
    /// and at `nil` with what the readings took as settled (`SettledExistence`).
    func outcome(
        of search: ([String?: [TimeConstraint]]) -> SearchOutcome,
        witnessedBy witness: ([String?: [TimeConstraint]]) -> SearchOutcome
    ) -> SearchOutcome {
        let read = { (constraints: [String?: [TimeConstraint]]) in
            constraints.mapValues { $0.map(map.reading) }.merging([nil: settled.facts], uniquingKeysWith: +)
        }
        
        return deferred.outcome { constraints in
            search(read(constraints))
        } witnessedBy: { constraints in
            witness(read(constraints))
        }
    }
    
    /// The constraints a proposition read in `branch` makes in one history, or its negation, as
    /// `proposition(_:isNegated:in:)` gives them, each read through the stops (`StageMap.reading(_:)`).
    func constraints(of proposition: Proposition, isNegated: Bool, in branch: String?) -> [TimeConstraint] {
        self.proposition(proposition, isNegated: isNegated, in: branch).map(map.reading)
    }
    
    /// Where the two stays of the stage fail `travel` in one history read in `branch`, or, negated, where they do not
    /// (`WhereaboutsReader.travelling(_:of:isNegated:)`); `.unknown` where it is not read.
    func travelling(_ pair: StayPair, of key: StageKey, isNegated: Bool, in branch: String?) -> [TimeConstraint] {
        (whereaboutsReaders[branch]?.travelling(pair, of: key, isNegated: isNegated) ?? [.unknown]).map(map.reading)
    }
    
    /// Where the stay is what puts the entity in `place` at `moment`, read in `branch`
    /// (`WhereaboutsReader.putting(_:of:stage:in:at:)`); `.unknown` where it is not read.
    func putting(
        _ stay: Whereabout,
        of key: StageKey,
        stage: String?,
        in place: String,
        at moment: Moment,
        in branch: String?
    ) -> [TimeConstraint] {
        let reader = whereaboutsReaders[branch]
        
        return (reader?.putting(stay, of: key, stage: stage, in: place, at: moment) ?? [.unknown]).map(map.reading)
    }
    
    /// Where the trip between the two stays of the stage needs no route, read in `branch`
    /// (`WhereaboutsReader.explaining(_:of:)`); `.unknown` where it is not read.
    func explaining(_ pair: StayPair, of key: StageKey, in branch: String?) -> [TimeConstraint] {
        (whereaboutsReaders[branch]?.explaining(pair, of: key) ?? [.unknown]).map(map.reading)
    }
    
    /// Where a trip between the two stays of the stage has a travel time of at most `most`, given by `route` where one
    /// is given, read in `branch` (`WhereaboutsReader.carrying(_:of:within:by:)`); `.unknown` where it is not read.
    func carrying(
        _ pair: StayPair,
        of key: StageKey,
        within most: Bound,
        by route: Int?,
        in branch: String?
    ) -> [TimeConstraint] {
        (whereaboutsReaders[branch]?.carrying(pair, of: key, within: most, by: route) ?? [.unknown]).map(map.reading)
    }
    
    /// Where the lapse of `effect`, at `index` of the event, happens for what it stops, read in `branch`, and where it
    /// does not: the fluent of an `attribute` or `relation` effect, believing a `believes` effect's claim, and knowing
    /// `knowing` for a `learns` effect. `.unknown` where it is not read.
    func lapse(
        of effect: Effect,
        at event: String,
        index: Int,
        knowing: Knowledge?,
        in branch: String?
    ) -> (happens: [TimeConstraint], fails: [TimeConstraint]) {
        let read = lapse(of: effect, at: event, effect: index, knowing: knowing, in: branch)
        
        return (happens: read.happens.map(map.reading), fails: read.fails.map(map.reading))
    }
    
    /// The cases in which a stop in the event `stop` is the first change to give up the claim of the `believes` effect
    /// at `index` of the event, read in `branch` (`KnowledgeReader.endings(of:effect:by:stage:believing:in:)`).
    func endings(
        of effect: Effect,
        at event: String,
        index: Int,
        in stop: String,
        branch: String?
    ) -> [[TimeConstraint]] {
        guard case let .believes(entity, stage, claim, false, _) = effect else { return [] }
        
        let cases = knowledgeReaders[branch]?.endings(
            of: event,
            effect: index,
            by: entity,
            stage: stage,
            believing: claim,
            in: stop
        )
        
        return (cases ?? [[.unknown]]).map { $0.map(map.reading) }
    }
    
    /// Whether the `tells` or `uses` way at `field` of the event, read in `branch`, needs a source of the entity
    /// knowing `knowledge` (`KnowledgeReader.needsSource(_:by:stage:at:field:selector:isLeft:)`).
    func needsSource(
        _ knowledge: Knowledge,
        by entity: String,
        stage: String?,
        at event: String,
        field: JSONPointer,
        selector: EventSelector?,
        in branch: String?,
        isLeft: ([TimeConstraint]) -> Bool
    ) -> Bool {
        knowledgeReaders[branch]?.needsSource(
            knowledge,
            by: entity,
            stage: stage,
            at: event,
            field: field,
            selector: selector
        ) { isLeft($0.map(map.reading)) } != false
    }
    
    /// The places that contain the stay's place other than itself, read in `branch`
    /// (`WhereaboutsReader.containers(of:)`).
    func containers(of stay: Whereabout, in branch: String?) -> (fixed: [String], moving: [String]) {
        whereaboutsReaders[branch]?.containers(of: stay) ?? (fixed: [], moving: [])
    }
    
    /// What `read` gives, the choices and positions its readings read, the rules they make and the splits of a course
    /// they read beyond the records' made for it alone: the readings of one search read one choice, one position at one
    /// instant and one course, and each search starts from the records'. What `mayMeet` rules out is settled in them
    /// (`SettledExistence`). With `isExhaustive`, no reading of a position is left out (`DeferredReadings`).
    func scoped<Result>(
        settledBy mayMeet: (([TimeConstraint]) -> Bool)?,
        isExhaustive: Bool = false,
        _ read: () throws -> Result
    ) rethrows -> Result {
        try settled.settled(by: mayMeet) {
            try choices.scoped {
                try book.scoped {
                    try deferred.scoped(isExhaustive: isExhaustive, isWhole: mayMeet != nil) {
                        try map.scoped { try containerLog.scoped(read) }
                    }
                }
            }
        }
    }
    
    /// What one side of the proposition reads, in `branch`: the constraints `constraints(of:isNegated:in:)` gives, with
    /// those of the readings the records put off, and the choices, each with the branch it is read in: those the
    /// records read in `branch` and those the proposition or its negation reads in any, the same on both sides. The
    /// position of a place that a `located` read asks something to be in is one (`ContainerLog`).
    func side(
        of proposition: Proposition,
        isNegated: Bool,
        in branch: String?
    ) -> (constraints: [TimeConstraint], choices: [(branch: String?, choice: Choice)]) {
        let held = choices.reading(in: branch).choices
        let asked = containerLog.read.filter { $0.branch == branch }
        let noted = choices.noting {
            book.noting {
                let ((holding, failing), containers) = containerLog.noting {
                    (
                        constraints(of: proposition, isNegated: false, in: branch),
                        constraints(of: proposition, isNegated: true, in: branch)
                    )
                }
                
                return (isNegated ? failing : holding) + positioning(containers)
            }
        }
        // Those the records put off are read here, as the search of a side numbers the nodes made before it alone.
        let left = choices.noting {
            book.noting { deferredConstraints() + positioning(asked) }
        }
        var nodes: Set<[Int]> = []
        let read = (held + noted.read + left.read.filter { $0.branch == branch }).filter { entry in
            nodes.insert(entry.choice.nodes).inserted
        }
        // The positions the reading makes at anchors lie where the rule puts them in every history of the side.
        let constraints = [noted.result, left.result].flatMap { read in
            read.result + read.allowed.map(map.reading)
        }
        
        return (constraints: constraints, choices: read)
    }
    
    /// Where the position of the stage says where it is at the anchor, read in `branch`: the stage holds the instant,
    /// and no lasting stay of it does. Elsewhere nothing binds the node of the position. With what binds it there, as
    /// the records may leave a position they read nothing of in a place that lies in the stage's own, and a side may
    /// read one in some of its cases alone.
    func givingPosition(of key: StageKey, at anchor: Anchor, in branch: String?) -> [TimeConstraint] {
        guard let stageReader = stageReaders[branch], let whereaboutsReader = whereaboutsReaders[branch] else {
            return [.unknown]
        }
        
        let map = map.reading(in: branch)
        let node = table.node(.event(anchor.event, anchor.point == .start ? .start : .end))
        let binding = whereaboutsReader.positioning(of: key, at: .anchor(anchor))
        let unheld = stays.whereabouts(of: key, in: map).filter(\.isLasting).map { stay in
            stageReader.meaning(stay, of: key, isNegated: true).or(stay.outside(node))
        }
        
        return ([TimeConstraint(map.holding(key, from: node, to: node))] + unheld + binding).map(map.reading)
    }
    
    /// Where the stage took part in the event, in `role` where one is given, or where it did not, read in `branch`
    /// (`EventPropositionReader.partaking(_:at:role:isNegated:)`); `.unknown` where it is not read.
    func partaking(
        _ key: StageKey,
        at event: String,
        role: CodePointString?,
        isNegated: Bool,
        in branch: String?
    ) -> [TimeConstraint] {
        let reader = eventReaders[branch]
        
        return (reader?.partaking(key, at: event, role: role, isNegated: isNegated) ?? [.unknown]).map(map.reading)
    }
    
    /// Each change of what the proposition reads, a `fluent` its fluent and a `knows` or `believes` of an entity its
    /// knowing or believing, each lapse, and no change, with where it is the last at or before the instant the
    /// proposition reads it at in `branch` (`FluentTimeReader`, `KnowledgeReader`); `nil` where it is not read.
    func lastChanges(of proposition: Proposition, in branch: String?) -> [LastChange]? {
        lastChangesRead(of: proposition, in: branch)?.map { last in
            LastChange(change: last.change, cases: last.cases.map { $0.map(map.reading) })
        }
    }
    
    /// Where the histories of the instant's branch give it as one at which the entity came to know what is known
    /// through no recorded way (`KnowledgeReader.coming(to:by:at:truth:)`).
    func coming(
        to knowledge: Knowledge,
        by entity: String,
        at instant: UnrecordedInstant
    ) -> TimeConstraint {
        guard let reader = knowledgeReaders[instant.branch] else { return .unknown }
        guard case let .proposition(proposition) = knowledge else {
            return map.reading(reader.coming(to: knowledge, by: entity, at: instant, truth: nil))
        }
        
        let holding = self.proposition(proposition, isNegated: false, in: instant.branch)
        let truth = holding.reduce(TimeConstraint.always) { $0.and($1) }
        
        return map.reading(reader.coming(to: knowledge, by: entity, at: instant, truth: truth))
    }
    
    /// Where the histories of the instant's branch give it as one at which the entity came to believe the proposition
    /// through no recorded way.
    func coming(
        believing proposition: Proposition,
        by entity: String,
        at instant: UnrecordedInstant
    ) -> TimeConstraint {
        let reader = knowledgeReaders[instant.branch]
        
        return map.reading(reader?.coming(believing: proposition, by: entity, at: instant) ?? .unknown)
    }
    
    /// Where the stop is that of the stage `key`, read in `branch`; `.unknown` where it is not read.
    func stopping(_ stop: StageStop, as key: StageKey, in branch: String?) -> TimeConstraint {
        map.reading(stageReaders[branch]?.stopping(stop, as: key) ?? .unknown)
    }
    
    // MARK: - Private
    /// Each record that has any points or constraints, as `read(_:)` gives it.
    private func times(of records: [CanonRecord]) -> [RecordTime] {
        let read = records.compactMap { record in
            deferred.reading(record: record.id) { self.read(form: record) }
        }
        let settled = deferred.settle()
        let times = read.map { $0.adding(settled[$0.id] ?? [], reading: map.reading) }
        // The readings put off are left open in it, so that it rules out no more than the records do.
        lazy var search = RelaxedSearch(nodeCount: table.count, records: times)
        let closing = deferred.closing { [map, settled = self.settled] constraints in
            let placed = settled.placements(of: constraints.flatMap(\.nodes))
            
            return search.rulesOut(constraints.map(map.reading) + placed)
        }
        
        return times.map { time in
            time.closed(by: (closing[time.id] ?? []).map { $0.map(map.reading) })
        }
    }
    
    /// What binds the position of each of the places, at the anchor it is asked at.
    private func positioning(_ containers: [ContainerLog.Container]) -> [TimeConstraint] {
        containers.flatMap { container in
            whereaboutsReaders[container.branch]?.positioning(container.place, at: container.moment) ?? []
        }
        .map(map.reading)
    }
    
    /// The lapse `lapse(of:at:index:knowing:in:)` reads.
    private func lapse(
        of effect: Effect,
        at event: String,
        effect index: Int,
        knowing: Knowledge?,
        in branch: String?
    ) -> (happens: [TimeConstraint], fails: [TimeConstraint]) {
        let unknown = (happens: [TimeConstraint.unknown], fails: [TimeConstraint.unknown])
        if let change = effect.change {
            let reader = fluentReaders[branch]
            
            return reader?.lapse(of: change.fluent, stage: effect.stage, event: event, effect: index) ?? unknown
        }
        switch effect {
        case let .believes(entity, stage, claim, _, _):
            return knowledgeReaders[branch]?.lapse(
                of: event,
                effect: index,
                by: entity,
                stage: stage,
                believing: claim
            ) ?? unknown
            
        case let .learns(entity, stage, _, _, _, _, _):
            guard let knowing else { return unknown }
            
            return knowledgeReaders[branch]?.lapse(
                of: event,
                effect: index,
                by: entity,
                stage: stage,
                knowing: knowing
            ) ?? unknown
            
        default:
            return unknown
        }
    }
    
    /// The last changes `lastChanges(of:in:)` reads.
    private func lastChangesRead(of proposition: Proposition, in branch: String?) -> [LastChange]? {
        switch proposition {
        case let .fluent(fluent, stage, at):
            return fluentReaders[branch]?.lastChanges(of: fluent, stage: stage, at: at)
            
        case let .knows(entity?, stage, knowledge, at, _):
            return knowledgeReaders[branch]?.lastChanges(of: entity, stage: stage, knowing: knowledge, at: at)
            
        case let .believes(entity?, stage, that, at, _):
            return knowledgeReaders[branch]?.lastChanges(of: entity, stage: stage, believing: that, at: at)
            
        default:
            return nil
        }
    }
    
    /// What reads knowing in the branch, with where a proposition holds in another.
    private func knowledgeReader(in branch: String?) -> KnowledgeReader? {
        knowledgeReaders[branch]?.reading { proposition, other in
            DefinitionalForm(conjunction: self.proposition(proposition, isNegated: false, in: other))
        }
    }
    
    /// The constraints a proposition read in `branch` makes in one history, or its negation: `not` swaps them and
    /// `in` reads its proposition in the branch it names at the same instants, as one placement of the points serves
    /// every branch. Outside a window is one of several alternatives. Each set of constraints holds in every history
    /// where the proposition holds, or fails where negated; a condition the atoms cannot state is carried as
    /// `.unknown`, so a placement found does not prove such a history.
    private func proposition(_ proposition: Proposition, isNegated: Bool, in branch: String?) -> [TimeConstraint] {
        switch proposition {
        case let .when(point, time):
            let node = reader.node(of: point)
            
            return holding(node, in: reader.windows(of: time, for: node), isNegated: isNegated)
            
        case let .elapsed(from, to, value):
            let node = reader.node(of: to)
            
            return holding(node, in: [reader.window(placing: value, after: from, for: node)], isNegated: isNegated)
            
        case let .precedes(earlier, later):
            let end = table.node(.event(earlier, .end))
            let start = table.node(.event(later, .start))
            
            return isNegated
                ? [TimeConstraint([.difference(from: end, to: start, most: Bound(0, isStrict: true))])]
                : [TimeConstraint([.difference(from: start, to: end, most: Bound(0))])]
            
        case let .not(inner):
            return self.proposition(inner, isNegated: !isNegated, in: branch)
            
        case let .holdsIn(named, inner):
            return self.proposition(inner, isNegated: isNegated, in: named)
            
        case .exists, .age, .lived:
            return stageReaders[branch]?.constraints(of: proposition, isNegated: isNegated) ?? [.unknown]
            
        case .did, .says:
            return eventReaders[branch]?.constraints(of: proposition, isNegated: isNegated) ?? [.unknown]
            
        case let .fluent(fluent, stage, at):
            let reader = fluentReaders[branch]
            
            return reader?.constraints(of: fluent, stage: stage, at: at, isNegated: isNegated) ?? [.unknown]
            
        case let .located(entity, stage, place, at):
            containerLog.add(place, at: at, in: branch)
            
            return whereaboutsReaders[branch]?.constraints(
                of: entity,
                stage: stage,
                place: place,
                at: at,
                isNegated: isNegated
            ) ?? [.unknown]
            
        case let .knows(entity, stage, knowledge, at, except):
            guard let knowledgeReader = knowledgeReader(in: branch) else { return [.unknown] }
            
            // The known proposition's constraint combines under the reading's connectives; its definitions hold beside.
            var truth: DefinitionalForm?
            if case let .proposition(inner) = knowledge {
                truth = DefinitionalForm(conjunction: self.proposition(inner, isNegated: isNegated, in: branch))
            }
            
            return knowledgeReader.constraints(
                of: entity,
                stage: stage,
                knowledge: knowledge,
                at: at,
                except: except ?? [],
                truth: truth?.constraint,
                isNegated: isNegated
            ) + (truth?.definitions ?? [])
            
        case let .believes(entity, stage, that, at, except):
            return knowledgeReaders[branch]?.constraints(
                of: entity,
                stage: stage,
                believing: that,
                at: at,
                except: except ?? [],
                isNegated: isNegated
            ) ?? [.unknown]
            
        case let .text(_, .some(truth)):
            return truth != isNegated ? [] : [.never]
            
        case let .text(text, nil):
            return [choices.reading(in: branch).text(text, isNegated: isNegated)]
        }
    }
    
    /// The record's points and constraints as its form gives them.
    private func read(form record: CanonRecord) -> RecordTime? {
        switch record.form {
        case let .event(event):
            return read(event, of: record)
            
        case let .calendar(calendar):
            return read(calendar, of: record)
            
        case let .statement(statement):
            return read(statement, of: record)
            
        case .recurrence:
            return RecordTime(
                id: record.id,
                constrainingValues: constrainingValues(record, fields: ["first", "every", "until"]),
                points: [.recurrence(record.id)],
                constraints: recurrences.constraints(of: record.id).map { BranchedConstraint($0) }
            )
            
        default:
            return nil
        }
    }
    
    /// Its start, its end not before it, and each presence inside it in the order start, `from`, `to`, end.
    private func read(_ event: Event, of record: CanonRecord) -> RecordTime {
        let start = table.node(.event(record.id, .start))
        let end = table.node(.event(record.id, .end))
        var points: [TimePoint] = [.event(record.id, .start), .event(record.id, .end)]
        var constraints = [TimeConstraint([.difference(from: end, to: start, most: Bound(0))])]
        // A released point keeps what these fields put on the other point alone.
        let isStartReleased = released == .event(record.id, .start)
        let isEndReleased = released == .event(record.id, .end)
        if let time = event.time {
            if !isStartReleased {
                constraints.append(membership(time, for: start))
            }
            if event.duration == nil, event.end == nil, !isEndReleased {
                constraints.append(membership(time, for: end))
            }
        }
        // An occurrence's start lies in a window whatever is released.
        if let id = event.occurrenceOf, let occurrence = recurrences.occurrence(starting: start, of: id) {
            constraints.append(occurrence)
        }
        if let duration = event.duration, !isStartReleased, !isEndReleased {
            constraints.append(lasting(duration, from: start, to: end))
        }
        if let time = event.end, !isEndReleased {
            constraints.append(membership(time, for: end))
        }
        for (index, participant) in (event.participants ?? []).enumerated() {
            var presence = [start, end]
            for (boundary, moment) in [(Boundary.start, participant.from), (Boundary.end, participant.to)] {
                guard let moment else { continue }
                
                let point = TimePoint.entry(record.id, index: index, boundary)
                let node = table.node(point)
                points.append(point)
                constraints.append(placing(node, at: moment))
                presence[boundary == .start ? 0 : 1] = node
            }
            if presence != [start, end] {
                let order = [start] + presence + [end]
                constraints.append(TimeConstraint(zip(order, order.dropFirst()).map { earlier, later in
                    .difference(from: later, to: earlier, most: Bound(0))
                }))
            }
        }
        // The lapse's node stands for its personal time: the start's grown by the span, read from the start's
        // personal origin (`PersonalPoint.moved(to:)`).
        for (index, effect) in (event.effects ?? []).enumerated() {
            guard let lasts = effect.lasts else { continue }
            
            let point = TimePoint.lapse(record.id, effect: index)
            let node = table.node(point)
            points.append(point)
            constraints.append(lasting(lasts, from: end, to: node))
        }
        // The stage reader of any branch reads an event's stage constraints in every branch the event holds in.
        constraints += stageReaders[branches[0]]?.constraints(of: event, id: record.id) ?? []
        var read = constraints.map { BranchedConstraint($0) }
        for branch in branches where event.holds(in: branch) {
            guard let knowledgeReader = knowledgeReader(in: branch) else { continue }
            
            read += knowledgeReader.constraints(of: event, id: record.id).map { BranchedConstraint($0, in: branch) }
            for proposition in knowledgeReader.asserted(by: event) {
                read += asserting(proposition, in: branch)
            }
        }
        // The lasting stays the event may begin or end lie between their bounds in each branch it holds in, and a move
        // of a place leaves no cycle there.
        for branch in branches where event.holds(in: branch) {
            guard let reader = whereaboutsReaders[branch] else { continue }
            
            read += (reader.bounds(at: record.id) + reader.cycles(at: record.id)).map { constraint in
                BranchedConstraint(constraint, in: branch)
            }
        }
        // Each position the records read at the event lies at a place that exists at its instant, or somewhere no
        // record names, in each branch, read or not: a reading that makes a position of its own meets it in the book.
        var positions: [BranchedConstraint] = []
        for branch in branches {
            guard let stageReader = stageReaders[branch] else { continue }
            
            positions += choices.reading(in: branch).positions(at: record.id)
                .map { stageReader.allowing($0.position, at: $0.instant) }
                .filter { !$0.isAlways }
                .map { BranchedConstraint($0, in: branch) }
        }
        
        return RecordTime(
            id: record.id,
            constrainingValues: constrainingValues(
                record,
                fields: ["time", "duration", "end", "occurrence_of", "place"],
                apart: apart(event, id: record.id)
            ),
            points: points,
            constraints: read + positions,
            invariants: positions
        )
    }
    
    /// Another calendar's start, and each era's start, placed as an event's start is.
    private func read(_ calendar: WorldCalendar, of record: CanonRecord) -> RecordTime {
        var points: [TimePoint] = []
        var constraints: [TimeConstraint] = []
        if calendar.base != nil, let start = calendar.start {
            let point = TimePoint.calendar(record.id, era: nil)
            let node = table.node(point)
            points.append(point)
            switch start {
            case let .anchor(anchor):
                constraints.append(placing(node, at: .anchor(anchor)))
                
            case let .time(time):
                constraints.append(membership(time, for: node))
                
            case let .date(date):
                constraints.append(placing(node, atStartOf: date))
            }
        }
        for era in calendar.eras {
            let point = TimePoint.calendar(record.id, era: era.name)
            points.append(point)
            constraints.append(membership(era.start, for: table.node(point)))
        }
        
        return RecordTime(
            id: record.id,
            constrainingValues: constrainingValues(record, fields: ["start"]),
            points: points,
            constraints: constraints.map { BranchedConstraint($0) }
        )
    }
    
    /// Its proposition holds in each branch it holds in.
    private func read(_ statement: Statement, of record: CanonRecord) -> RecordTime {
        RecordTime(
            id: record.id,
            constrainingValues: constrainingValues(record, fields: ["holds"]),
            points: points(of: statement.holds),
            constraints: branches.filter { statement.holds(in: $0) }.flatMap { branch in
                asserting(statement.holds, in: branch)
            }
        )
    }
    
    /// The constraints of a proposition a record of `branch` says is true, each in the branch it is read in: under an
    /// `in`, itself or the `not` of one, that is the branch it names.
    private func asserting(_ proposition: Proposition, in branch: String?) -> [BranchedConstraint] {
        var read = (proposition: proposition, branch: branch)
        while true {
            switch read.proposition {
            case let .not(inner):
                read.proposition = inner
                
            case let .holdsIn(named, inner):
                read = (proposition: inner, branch: named)
                
            default:
                return self.proposition(proposition, isNegated: false, in: branch).map { constraint in
                    BranchedConstraint(constraint, in: read.branch)
                }
            }
        }
    }
    
    private func holding(_ node: Int, in windows: [PointWindow], isNegated: Bool) -> [TimeConstraint] {
        guard isNegated else { return [TimeConstraint(windows.flatMap { $0.membership(of: node) })] }
        
        return [TimeConstraint(alternatives: windows.flatMap { $0.complement(of: node) })]
    }
    
    private func points(of proposition: Proposition) -> [TimePoint] {
        switch proposition {
        case let .when(anchor, _):
            return [point(of: anchor)]
            
        case let .elapsed(from, to, _):
            return [point(of: from), point(of: to)]
            
        case let .precedes(earlier, later):
            return [.event(earlier, .end), .event(later, .start)]
            
        case let .not(inner):
            return points(of: inner)
            
        case let .holdsIn(_, inner):
            return points(of: inner)
            
        case let .exists(_, _, .anchor(anchor)), let .age(_, _, _, .anchor(anchor), _),
            let .fluent(_, _, .anchor(anchor)), let .located(_, _, _, .anchor(anchor)),
            let .knows(_, _, _, .anchor(anchor), _), let .believes(_, _, _, .anchor(anchor), _):
            return [point(of: anchor)]
            
        case let .lived(_, _, from, to, _):
            return [point(of: from), point(of: to)]
            
        default:
            return []
        }
    }
    
    private func point(of anchor: Anchor) -> TimePoint {
        .event(anchor.event, anchor.point == .start ? .start : .end)
    }
    
    private func membership(_ time: Time, for node: Int) -> TimeConstraint {
        TimeConstraint(reader.windows(of: time, for: node).flatMap { $0.membership(of: node) })
    }
    
    /// An anchor places the point at the anchor's point, a time as an event's `time` places its start.
    private func placing(_ node: Int, at moment: Moment) -> TimeConstraint {
        switch moment {
        case let .anchor(anchor):
            let anchorNode = reader.node(of: anchor)
            
            return TimeConstraint([
                .difference(from: anchorNode, to: node, most: Bound(0)),
                .difference(from: node, to: anchorNode, most: Bound(0))
            ])
            
        case let .time(time):
            return membership(time, for: node)
            
        case let .span(from, to):
            return TimeConstraint([
                .difference(from: node, to: table.node(from), most: Bound(0)),
                .difference(from: table.node(to), to: node, most: Bound(0))
            ])
        }
    }
    
    private func placing(_ node: Int, atStartOf date: CalendarDate) -> TimeConstraint {
        let start = reader.start(of: date)
        
        return TimeConstraint([
            .difference(from: start.node, to: node, most: Bound(start.offset)),
            .difference(from: node, to: start.node, most: Bound(-start.offset))
        ])
    }
    
    /// The end lies after the start by as long as the span or the range lasts.
    private func lasting(_ span: SpanRange, from start: Int, to end: Int) -> TimeConstraint {
        let lasting = reader.lasting(span)
        var atoms: [TimeAtom] = []
        if let least = lasting.least {
            atoms.append(.difference(from: end, to: start, most: Bound(-least.value)))
        }
        if let most = lasting.most {
            atoms.append(.difference(from: start, to: end, most: most))
        }
        
        return TimeConstraint(atoms)
    }
    
    /// The entries of the event's `involves` and its effects that refer to an entity without `stage` where no one stage
    /// of it can be meant (`StageMap.isApart(_:at:)`).
    private func apart(_ event: Event, id: String) -> [JSONPointer] {
        func isApart(_ reference: EntityReference) -> Bool {
            reference.stage == nil && map.isApart(reference.entity, at: id)
        }
        let involved = (event.involves ?? []).indices.filter { isApart((event.involves ?? [])[$0]) }
        let changed = (event.effects ?? []).indices.filter { index in
            (event.effects ?? [])[index].referring.contains(where: isApart)
        }
        
        return involved.map { JSONPointer().appending("involves").appending($0) }
            + changed.map { JSONPointer().appending("effects").appending($0) }
    }
    
    /// From a JSON Pointer within the record to the value there, for each value that makes a time constraint: the
    /// `fields` it holds, each entry of `participants` and `uses`, each `exists`, `location` and `learns` effect and
    /// each effect with `lasts`, each entry of `involves` and effect among `apart`, and each era's `start`.
    private func constrainingValues(
        _ record: CanonRecord,
        fields: [String],
        apart: [JSONPointer] = []
    ) -> JSONObject {
        var members: [JSONMember] = []
        for field in fields {
            if let value = record.object[field] {
                members.append(JSONMember(name: JSONPointer().appending(field).text, value: value))
            }
        }
        for field in ["participants", "involves", "uses", "effects", "eras"] {
            guard case let .array(entries) = record.object[field] else { continue }
            
            for (index, entry) in entries.enumerated() {
                let pointer = JSONPointer().appending(field).appending(index)
                switch field {
                case "involves":
                    guard apart.contains(pointer) else { continue }
                    
                    members.append(JSONMember(name: pointer.text, value: entry))
                    
                case "effects":
                        guard
                        case let .object(effect) = entry,
                        case let .string(kind) = effect["kind"],
                        RecordTimeReader.quotedEffects.contains(kind)
                            || effect["lasts"] != nil
                            || apart.contains(pointer)
                    else {
                        continue
                    }
                    
                    members.append(JSONMember(name: pointer.text, value: entry))
                    
                case "eras":
                    guard case let .object(era) = entry, let start = era["start"] else { continue }
                    
                    members.append(JSONMember(name: pointer.appending("start").text, value: start))
                    
                default:
                    members.append(JSONMember(name: pointer.text, value: entry))
                }
            }
        }
        
        return JSONObject(distinct: members)
    }
}
