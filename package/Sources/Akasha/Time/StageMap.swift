//
//  StageMap.swift
//  Akasha
//

/// The stages of the world's entities and the nodes of their readings, read once from every record's `exists` effects,
/// so the constraints each record makes name the same nodes. A reading is a stage read in one branch, its stop and
/// origin nodes of its own. Where no stage may split or merge, the readings that reach one root are one course, each on
/// the line of every other; where they may, or a course's line hangs on the stage a stop is picked for, `StageGraph`
/// reads each line, one for each choice of stages. Rank nodes keep a reading out of its own predecessors.
struct StageMap {
    // MARK: - Property
    /// A placement of a node in a stage (`placements(at:in:orderedWith:)`), with the lived stretch it lies inside, none
    /// outside every one.
    private typealias Placed = (
        origin: Int,
        alternatives: [[TimeAtom]],
        condition: TimeFormula,
        inside: LivedStretchOrigins?
    )
    
    private(set) var branch: String?
    /// Every branch of the world in ascending code point order, or `nil` alone in a world without branches.
    let branches: [String?]
    /// By branch and then stage, the reading of each stage in the branch.
    private var readings: [String?: [StageKey: StageFrame]]
    /// Each entity's stages: its first stages, then its later ones, each in ascending order of their events' ids.
    private let stagesOfEntity: [String: [StageKey]]
    /// By event, the branches it holds in, in the order of `branches`.
    private let holders: [String: [String?]]
    /// By entity, its stops, in order.
    private let stopsOfEntity: [String: [StageStop]]
    /// By stop, the stages it may belong to, one stage in every branch its event holds in.
    private let stops: [StageStop: [StageKey]]
    /// By stop, the ways it and the stops before it that may share a stage with it belong to stages, no stage holding
    /// two of them in a shared branch: each by stop, the stage it belongs to.
    private let stopChoices: [StageStop: [[StageStop: StageKey]]]
    /// By branch and then stop, the node the origin of the stop's reading there is bound to, which a start continuing
    /// the stop reads.
    private let lags: [String?: [StageStop: Int]]
    /// By branch and then stop, the node the rank of the stop's reading there is bound to, which a start continuing
    /// the stop ranks after, for an entity whose stages may continue themselves.
    private let stopRanks: [String?: [StageStop: Int]]
    /// By event and then entity, the stage a start in the event begins.
    private let starts: [String: [String: StageKey]]
    /// By later stage, the stops its start is `from`, in the order recorded.
    private let froms: [StageKey: [StageStop]]
    /// By stop, the later stages whose starts are `from` it, in the order recorded.
    private let continuations: [StageStop: [StageKey]]
    /// By branch and then stage, the rank node of the stage's reading there, for an entity whose stages may continue
    /// themselves.
    private let ranks: [String?: [StageKey: Int]]
    /// By entity, the lines of its readings by branch and stage: each always where its stages are one course
    /// (`StageCourse`), else as `StageGraph` gives, where the stops it is read over are picked for the stages that
    /// give it.
    private var linesOfEntity: [String: [String?: [StageKey: [StageLine]]]]
    /// By event and then entry index, the lived stretch of each participant entry with `lived`.
    private var stretches: [String: [Int: LivedStretch]] = [:]
    private let interior: LivedStretchInterior
    /// The world's nodes, of which the point of a lapse across a lived stretch is made.
    private let table: PointTable
    private let picks: StagePickTable
    /// By stop, the pick of the stage it belongs to, where it may be one of several.
    private let stopPicks: [StageStop: StagePick]
    let pickedStops: PickedStopTable
    /// By branch, the entities whose stages there follow one another in one line (`isCourse(of:)`).
    private var courses: [String?: Set<String>] = [:]
    /// By branch and then stage, the stages whose readings there its reading may have among its predecessors, each with
    /// where it does.
    private var predecessors: [String?: [StageKey: [StageKey: TimeFormula]]] = [:]
    
    /// The readings in `branch`.
    var frames: [StageKey: StageFrame] {
        readings[branch] ?? [:]
    }
    
    // MARK: - Initializer
    init(canon: Canon, table: PointTable) {
        let branches: [String?] = canon.branches.isEmpty ? [nil] : canon.branches
        var entities: [String] = []
        var firsts: [String: [String]] = [:]
        var laters: [String: [String]] = [:]
        var starts: [String: [String: StageKey]] = [:]
        var stopsOfEntity: [String: [StageStop]] = [:]
        // By stop, the stage its `stage` names.
        var named: [StageStop: String] = [:]
        var continued: [String: [(key: StageKey, events: [String])]] = [:]
        var holders: [String: [String?]] = [:]
        for record in canon.records {
            if case .entity = record.form {
                entities.append(record.id)
            }
            guard case let .event(event) = record.form else { continue }
            
            holders[record.id] = branches.filter { event.holds(in: $0) }
            for (index, effect) in (event.effects ?? []).enumerated() {
                guard case let .exists(entity, change) = effect else { continue }
                
                switch change {
                case .firstStart:
                    firsts[entity, default: []].append(record.id)
                    starts[record.id, default: [:]][entity] = StageKey(entity: entity, start: record.id)
                    
                case let .stop(stage):
                    let stop = StageStop(event: record.id, effect: index)
                    stopsOfEntity[entity, default: []].append(stop)
                    named[stop] = stage
                    
                case let .laterStart(from, _):
                    let key = StageKey(entity: entity, start: record.id)
                    laters[entity, default: []].append(record.id)
                    starts[record.id, default: [:]][entity] = key
                    continued[entity, default: []].append((key: key, events: from))
                }
            }
        }
        for entity in entities {
            stopsOfEntity[entity]?.sort()
        }
        // An event a `from` names holds one stop of the entity, as the reference phase holds it to.
        var froms: [StageKey: [StageStop]] = [:]
        var continuations: [StageStop: [StageKey]] = [:]
        for (entity, starts) in continued {
            for (key, events) in starts {
                let stops = events.compactMap { event in stopsOfEntity[entity]?.first { $0.event == event } }
                froms[key] = stops
                for stop in stops {
                    continuations[stop, default: []].append(key)
                }
            }
        }
        // A stage is in each branch its start's event holds in.
        func isIn(_ key: StageKey, _ branch: String?) -> Bool {
            key.start.map { holders[$0]?.contains(branch) == true } ?? true
        }
        
        var stagesOfEntity: [String: [StageKey]] = [:]
        for entity in entities {
            let first = firsts[entity]?.map { StageKey(entity: entity, start: $0) }
            let later = (laters[entity] ?? []).map { StageKey(entity: entity, start: $0) }
            stagesOfEntity[entity] = (first ?? [StageKey(entity: entity, start: nil)]) + later
        }
        
        let picks = StagePickTable(table: table)
        var stops: [StageStop: [StageKey]] = [:]
        var stopPicks: [StageStop: StagePick] = [:]
        var stopChoices: [StageStop: [[StageStop: StageKey]]] = [:]
        var candidatesOfEntity: [String: [StageStop: [StageKey]]] = [:]
        var lags: [String?: [StageStop: Int]] = [:]
        var stopped: [String?: Set<StageKey>] = [:]
        for entity in entities {
            let line = stagesOfEntity[entity] ?? []
            let ownStops = stopsOfEntity[entity] ?? []
            var candidatesOfStop: [StageStop: [StageKey]] = [:]
            for stop in ownStops {
                let held = holders[stop.event] ?? []
                let successors = continuations[stop] ?? []
                var candidates = line
                if let stage = named[stop] {
                    candidates = [StageKey(entity: entity, start: stage)]
                } else {
                    // A reading has one stop, so a stage another stop of a shared branch names is not this one's; and
                    // a stage started `from` this stop is not the one it ends.
                    let taken = Set(ownStops.compactMap { other in
                        other != stop && holders[other.event]?.contains { held.contains($0) } == true
                            ? named[other]
                            : nil
                    })
                    candidates.removeAll { key in
                        key.start.map { taken.contains($0) } ?? false || successors.contains(key)
                    }
                }
                // A stop belongs to one stage in every branch its event holds in.
                candidates.removeAll { key in !held.allSatisfy { isIn(key, $0) } }
                candidatesOfStop[stop] = candidates
            }
            let chosen = Self.stopChoices(of: candidatesOfStop, holders: holders)
            for (stop, choices) in chosen.choices {
                let candidates = chosen.candidates[stop] ?? []
                stops[stop] = candidates
                candidatesOfEntity[entity, default: [:]][stop] = candidates
                stopChoices[stop] = choices
                if candidates.count > 1 {
                    let field = JSONPointer().appending("effects").appending(stop.effect)
                    stopPicks[stop] = StagePick(stages: candidates, node: picks.node(at: stop.event, field: field))
                }
                for branch in holders[stop.event] ?? [] {
                    lags[branch, default: [:]][stop] = table.makeNode()
                    stopped[branch, default: []].formUnion(candidatesOfStop[stop] ?? [])
                }
            }
        }
        
        var readings: [String?: [StageKey: StageFrame]] = [:]
        for branch in branches {
            for key in entities.flatMap({ stagesOfEntity[$0] ?? [] }) where isIn(key, branch) {
                let start = key.start.map { table.node(.event($0, .start)) }
                // The personal time of a first stage is 0 at its recorded start.
                let isFirst = key.start.map { firsts[key.entity]?.contains($0) == true } ?? true
                readings[branch, default: [:]][key] = StageFrame(
                    start: start,
                    stop: stopped[branch]?.contains(key) == true ? table.makeNode() : nil,
                    origin: isFirst ? start ?? table.makeNode() : table.makeNode()
                )
            }
        }
        
        // Where no stop belongs to a stage for certain, its stop node lies at the stop picked for it, or past every
        // instant where none is.
        var pickedStops: [Int: PickedStop] = [:]
        for branch in branches {
            for (key, frame) in readings[branch] ?? [:] {
                guard let node = frame.stop else { continue }
                
                let held = (stopsOfEntity[key.entity] ?? []).filter { holders[$0.event]?.contains(branch) == true }
                guard !held.contains(where: { stops[$0] == [key] }) else { continue }
                
                let pickings = held.compactMap { stop in
                    stopPicks[stop].flatMap { $0.stages.contains(key) ? $0 : nil }
                }
                pickedStops[node] = PickedStop(
                    picked: .any(pickings.map { pick in .all(pick.picking(key).map { .atom($0) }) }),
                    unpicked: .all(pickings.map { pick in
                        .any(pick.missing(key).map { atoms in .all(atoms.map { .atom($0) }) })
                    })
                )
            }
        }
        
        var ranks: [String?: [StageKey: Int]] = [:]
        var stopRanks: [String?: [StageStop: Int]] = [:]
        var linesOfEntity: [String: [String?: [StageKey: [StageLine]]]] = [:]
        var stagesOfCourse: [String: [String?: [StageKey: [String?: Set<StageKey>]]]] = [:]
        for entity in entities {
            let stages = stagesOfEntity[entity] ?? []
            let laterStages = stages.filter { froms[$0] != nil }
            let ofEntity = laterStages.reduce(into: [:]) { $0[$1] = froms[$1] }
            let candidates = candidatesOfEntity[entity] ?? [:]
            let course = StageCourse(
                stages: stages,
                branches: branches,
                froms: ofEntity,
                candidates: candidates,
                holders: holders
            ).lines
            if let course {
                stagesOfCourse[entity] = course
            } else {
                let graph = StageGraph(
                    stages: stages,
                    branches: branches,
                    froms: ofEntity,
                    candidates: candidates,
                    holders: holders
                )
                linesOfEntity[entity] = Self.lines(of: graph, picks: stopPicks)
            }
            
            if Self.mayContinueItself(laterStages, froms: froms, stops: stops) {
                for branch in branches {
                    for key in stages where isIn(key, branch) {
                        ranks[branch, default: [:]][key] = table.makeNode()
                    }
                }
                for stop in stopsOfEntity[entity] ?? [] {
                    for branch in holders[stop.event] ?? [] {
                        stopRanks[branch, default: [:]][stop] = table.makeNode()
                    }
                }
            }
        }
        
        self.branch = branches[0]
        self.branches = branches
        self.readings = readings
        self.stagesOfEntity = stagesOfEntity
        self.holders = holders
        self.stopsOfEntity = stopsOfEntity
        self.stops = stops
        self.stopChoices = stopChoices
        self.lags = lags
        self.starts = starts
        self.froms = froms
        self.continuations = continuations
        self.ranks = ranks
        self.stopRanks = stopRanks
        self.linesOfEntity = linesOfEntity
        self.interior = LivedStretchInterior(table: table)
        self.table = table
        self.picks = picks
        self.stopPicks = stopPicks
        self.pickedStops = PickedStopTable(stops: pickedStops)
        readStretches(of: canon, entities: entities, table: table)
        for branch in branches {
            for entity in entities {
                let stages = stages(of: entity, in: branch)
                if follows(stages, in: branch) {
                    courses[branch, default: []].insert(entity)
                }
                for later in stages where froms[later] != nil {
                    for key in stages where key != later {
                        let condition = ranking(key, before: later, in: branch)
                            ?? reaching(key, from: later, in: branch)
                        if !condition.isNever {
                            predecessors[branch, default: [:]][later, default: [:]][key] = condition
                        }
                    }
                }
                for (key, stages) in stagesOfCourse[entity]?[branch] ?? [:] {
                    let line = line(of: key, in: branch, on: stages)
                    self.linesOfEntity[entity, default: [:]][branch, default: [:]][key] = [line]
                }
            }
        }
    }
    
    // MARK: - Public
    /// The same stages, read in `branch`.
    func reading(in branch: String?) -> StageMap {
        var map = self
        map.branch = branch
        
        return map
    }
    
    /// What `read` gives, the splits of the course it reads inside lived stretches (`LivedStretchInterior.scoped(_:)`)
    /// and the picks at instants (`StagePickTable.scoped(_:)`) made for it alone.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        try picks.scoped { try interior.scoped(read) }
    }
    
    /// The branches the event holds in; none for an id that is not an event's.
    func branches(of event: String) -> [String?] {
        holders[event] ?? []
    }
    
    func frame(of key: StageKey, in branch: String?) -> StageFrame? {
        readings[branch]?[key]
    }
    
    /// The stages a reference to `entity` may mean: the one `stage` names; in `event`, the one its start begins or its
    /// stop ends where it holds exactly one start or stop of the entity; otherwise any, of which the reference means
    /// one that holds it. A reference in an event means one stage in every branch the event holds in that has a stage
    /// of the entity, and a reference read at an instant one in `branch`.
    func stages(meant entity: String, stage: String?, at event: String?) -> [StageKey] {
        if let stage {
            return [StageKey(entity: entity, start: stage)]
        }
        guard let event else { return (stagesOfEntity[entity] ?? []).filter { frame(of: $0, in: branch) != nil } }
        
        let ended = self.stops(of: entity, at: event)
        if let start = starts[event]?[entity], ended.isEmpty {
            return [start]
        }
        if ended.count == 1, starts[event]?[entity] == nil {
            return stages(endedBy: ended[0])
        }
        let held = branches(of: event).filter { !stages(of: entity, in: $0).isEmpty }
        guard !held.isEmpty else { return [] }
        
        return (stagesOfEntity[entity] ?? []).filter { key in held.allSatisfy { frame(of: key, in: $0) != nil } }
    }
    
    /// Whether the entity has stages in the branches the event holds in and no one of them in each that has one, so
    /// that a reference there without `stage` can mean none.
    func isApart(_ entity: String, at event: String) -> Bool {
        stages(meant: entity, stage: nil, at: event).isEmpty
            && branches(of: event).contains { !stages(of: entity, in: $0).isEmpty }
    }
    
    func stages(meant reference: EventReference) -> [StageKey] {
        stages(meant: reference.entity, stage: reference.stage, at: reference.event)
    }
    
    /// The stage the reference means, among those it may mean: one node every reading of it reads where they are more
    /// than one, the stop's where it has one (`stopPick(meant:stage:at:)`).
    func pick(by reference: EventReference) -> StagePick {
        if let pick = stopPick(meant: reference.entity, stage: reference.stage, at: reference.event) {
            return pick
        }
        
        let stages = stages(meant: reference)
        let node = stages.count > 1 ? picks.node(at: reference.event, field: reference.field) : nil
        
        return StagePick(stages: stages, node: node)
    }
    
    /// The stage the reference reads in `branch` where it means its entity out of world time: the one it names, or one
    /// of those of the entity there, which each history picks.
    func outsidePick(by reference: EventReference) -> StagePick {
        let stages = stages(meant: reference.entity, stage: reference.stage, at: nil)
        let node = stages.count > 1 ? picks.node(outsideAt: reference.event, field: reference.field, in: branch) : nil
        
        return StagePick(stages: stages, node: node)
    }
    
    /// The stage a reference to `entity` read at the instant `node` means, the one `stage` names or else one every
    /// reading there shares (`StagePickTable.node(of:at:in:)`), where it agrees with the picks read before it.
    func pick(of entity: String, stage: String?, at node: Int) -> (pick: StagePick, agreement: TimeConstraint) {
        let stages = stages(meant: entity, stage: stage, at: nil)
        guard stages.count > 1 else { return (pick: StagePick(stages: stages, node: nil), agreement: .always) }
        
        let read = picks.node(of: entity, at: node, in: branch)
        
        return (pick: StagePick(stages: stages, node: read.node), agreement: read.agreement)
    }
    
    /// Whether a record reads the stage a reference to `entity` without `stage` means at an instant or over a window.
    func isPicked(_ entity: String) -> Bool {
        picks.isRead(entity, in: branch)
    }
    
    /// Makes `rule` bind every pick of its entities in the map's branch (`StagePickTable.binding(_:in:)`): the rules
    /// before it, and where the picks read so far meet it.
    func binding(_ rule: WindowRule) -> (earlier: [WindowRule], met: [DefinitionalForm]) {
        picks.binding(rule, in: branch)
    }
    
    /// The pick of the stage the stop belongs to; none where it may belong to one alone.
    func pick(of stop: StageStop) -> StagePick? {
        stopPicks[stop]
    }
    
    /// The stop's pick a reference to `entity` in `event` naming `stage` reads: where it names none and the event
    /// holds one stop of the entity and no start, as the stage it means is the one the stop belongs to.
    func stopPick(meant entity: String, stage: String?, at event: String) -> StagePick? {
        let ended = stops(of: entity, at: event)
        guard stage == nil, starts[event]?[entity] == nil, ended.count == 1 else { return nil }
        
        return stopPicks[ended[0]]
    }
    
    /// The constraint with each atom that reads a stop node read as it holds in the history (`PickedStopTable`).
    func reading(_ constraint: TimeConstraint) -> TimeConstraint {
        pickedStops.reading(constraint)
    }
    
    /// Where the stop node of a reading lies at a stop, so that instants lie past it (`PickedStopTable`).
    func lying(_ stop: Int) -> TimeConstraint {
        pickedStops.lying(stop)
    }
    
    /// Whether the event holds exactly one start or stop of the entity, which gives the stage a reference there means.
    func fixesStage(of entity: String, at event: String) -> Bool {
        stops(of: entity, at: event).count + (starts[event]?[entity] == nil ? 0 : 1) == 1
    }
    
    /// The stops the later stage's start is `from`, in the order recorded; none for a first stage.
    func stops(continuedBy key: StageKey) -> [StageStop] {
        froms[key] ?? []
    }
    
    /// The stops of `entity` the event holds, in the order of its effects.
    func stops(of entity: String, at event: String) -> [StageStop] {
        (stopsOfEntity[entity] ?? []).filter { $0.event == event }
    }
    
    /// The stages the stop may belong to.
    func stages(endedBy stop: StageStop) -> [StageKey] {
        stops[stop] ?? []
    }
    
    /// The ways the stop and the stops before it that may share a stage with it belong to stages, each by stop, as
    /// `stopChoices` holds them.
    func choices(of stop: StageStop) -> [[StageStop: StageKey]] {
        stopChoices[stop] ?? []
    }
    
    func lag(of stop: StageStop, in branch: String?) -> Int? {
        lags[branch]?[stop]
    }
    
    /// The lines of the stage's reading in `branch`, each where its condition holds: one in a course, and elsewhere as
    /// `StageGraph` gives. `nil` where they are not known (`StageGraph`).
    func lines(of key: StageKey) -> [StageLine]? {
        linesOfEntity[key.entity]?[branch]?[key]
    }
    
    /// The readings of the entity's stages on the lines of those in `branch`, by branch and then in the order of its
    /// stages: every reading of the entity where a line is not known.
    func readingsOnLines(of entity: String) -> [(branch: String?, key: StageKey)] {
        let stages = stagesOfEntity[entity] ?? []
        let lines = readings(of: entity).map { lines(of: $0) }
        let isKnown = lines.allSatisfy { $0 != nil }
        let held = lines.flatMap { $0 ?? [] }
        
        return branches.flatMap { read in
            stages.filter { key in
                frame(of: key, in: read) != nil
                    && (!isKnown || held.contains { $0.stages[read]?.contains(key) == true })
            }.map { (branch: read, key: $0) }
        }
    }
    
    /// The branches in which the line begins, those of its readings before the reading and its own that continue none.
    func beginningBranches(of line: StageLine) -> [String?] {
        branches.filter { line.past[$0]?.keys.contains { froms[$0] == nil } == true }
    }
    
    /// The entity's stages read in `branch`, in order.
    func readings(of entity: String) -> [StageKey] {
        (stagesOfEntity[entity] ?? []).filter { frame(of: $0, in: branch) != nil }
    }
    
    /// Whether two of the entity's lines in `branch` part, as after a split, so that neither of two stages knows what
    /// the other came to know: neither line holds the other. Lines that are not known are taken as one.
    func hasPartedLines(of entity: String) -> Bool {
        var stages: [[(branch: String?, key: StageKey)]] = []
        for key in readings(of: entity) {
            guard let lines = lines(of: key) else { return false }
            
            stages += lines.map { line in
                line.stages.flatMap { branch, keys in keys.map { (branch: branch, key: $0) } }
            }
        }
        func isHeld(
            _ line: [(branch: String?, key: StageKey)],
            in other: [(branch: String?, key: StageKey)]
        ) -> Bool {
            line.allSatisfy { one in other.contains { $0 == one } }
        }
        
        return stages.indices.contains { index in
            stages[..<index].contains { !isHeld($0, in: stages[index]) && !isHeld(stages[index], in: $0) }
        }
    }
    
    /// Where a start in `branch` is `from` the stage's stop there, so that the entity out of world time reads the
    /// stage's personal time at its stop: of a stage that has a stop, as nothing is read past one that has none.
    func continued(_ key: StageKey) -> TimeFormula {
        // The first stage of a line of several has a next one.
        if froms[key] == nil, isCourse(of: key.entity), stages(of: key.entity, in: branch).count > 1 {
            return .always
        }
        
        let mine = (stopsOfEntity[key.entity] ?? []).filter { stop in
            holders[stop.event]?.contains(branch) == true && stops[stop]?.contains(key) == true
        }
        let read = mine.filter { stop in
            (continuations[stop] ?? []).contains { frame(of: $0, in: branch) != nil }
        }
        guard read.count < mine.count || mine.isEmpty else { return .always }
        
        return .any(read.map { belonging($0, to: key) })
    }
    
    /// Where the reading of the stage `later` in `branch` has that of `key` there among its predecessors.
    func continuing(_ later: StageKey, _ key: StageKey) -> TimeFormula {
        predecessors[branch]?[later]?[key] ?? .never
    }
    
    /// Whether the entity's stages in the branch follow one another in one line, whichever stages its stops belong to.
    func isCourse(of entity: String) -> Bool {
        courses[branch]?.contains(entity) == true
    }
    
    /// Where the stop belongs to the stage `key` in `branch`, the rank of its reading there is the stop's,
    /// which the starts continuing it rank after (`ordering(ofStartOf:in:)`); none where the entity's stages cannot
    /// continue themselves.
    func ordering(of stop: StageStop, as key: StageKey, in branch: String?) -> [TimeAtom] {
        guard let rank = ranks[branch]?[key], let stopRank = stopRanks[branch]?[stop] else { return [] }
        
        return [
            .difference(from: rank, to: stopRank, most: Bound(0)),
            .difference(from: stopRank, to: rank, most: Bound(0))
        ]
    }
    
    /// The reading of the later stage `key` in `branch` ranks after the stops its start is `from`, each as read for
    /// it, so no stage continues itself through any number of starts; none where the entity's stages cannot continue
    /// themselves.
    func ordering(ofStartOf key: StageKey, in branch: String?) -> [TimeAtom] {
        guard let rank = ranks[branch]?[key] else { return [] }
        
        return (froms[key] ?? []).compactMap { stop in
            guard
                let read = readBranch(ofStop: stop.event, from: branch).first,
                let stopRank = stopRanks[read]?[stop]
            else {
                return nil
            }
            
            return .difference(from: rank, to: stopRank, most: Bound(0, isStrict: true))
        }
    }
    
    /// The branch the stop in `event` is read in for a start in `branch`: that branch where the event holds there, and
    /// otherwise the one branch it holds in. None where the event holds in several branches but not in `branch`, which
    /// the reference phase refuses.
    func readBranch(ofStop event: String, from branch: String?) -> [String?] {
        let held = holders[event] ?? []
        if held.contains(branch) {
            return [branch]
        }
        
        return held.count == 1 ? held : []
    }
    
    /// The stage holds `from` to `to` in `branch`: `from` not before its start, `to` not after its stop. A stage not
    /// in the branch holds nothing there.
    func holding(_ key: StageKey, from: Int, to: Int) -> [TimeAtom] {
        holding(key, in: branch, from: from, to: to)
    }
    
    func holding(_ key: StageKey, in branch: String?, from: Int, to: Int) -> [TimeAtom] {
        guard let frame = frame(of: key, in: branch) else { return [.never] }
        
        var atoms: [TimeAtom] = []
        if let start = frame.start {
            atoms.append(.difference(from: from, to: start, most: Bound(0)))
        }
        if let stop = frame.stop {
            atoms.append(.difference(from: stop, to: to, most: Bound(0)))
        }
        
        return atoms
    }
    
    /// Where the stage holds the reference's instants in every branch its event holds in that has the stage.
    func holding(_ key: StageKey, over reference: EventReference) -> [TimeAtom] {
        branches(of: reference.event)
            .filter { frame(of: key, in: $0) != nil }
            .flatMap { holding(key, in: $0, from: reference.from, to: reference.to) }
    }
    
    /// The lived stretch of the event's participant entry at `entry`; none where the entry has no `lived`.
    func stretch(at event: String, entry: Int) -> LivedStretch? {
        stretches[event]?[entry]
    }
    
    /// The personal times `node` may have in the stage's reading in the map's branch, each read where its condition
    /// holds: before every lived stretch the reading holds, from its origin; after one and before the next, from the
    /// origin after it; or inside one, from an origin of its own (`LivedStretchInterior`) between those at its start
    /// and end, on one course with each point and split read inside it before. None where the stage has no reading
    /// here.
    func personal(at node: Int, in key: StageKey) -> [PersonalPoint] {
        guard let frame = frames[key] else { return [] }
        
        let stretches = frame.stretches
        var points = [PersonalPoint(node: node, origin: frame.origin, condition: .all(stretches.map { origins in
            Self.any(origins.stretch.pick.missing(key) + [Self.notAfter(node, origins.stretch.start)])
        }))]
        for (index, origins) in stretches.enumerated() {
            let stretch = origins.stretch
            let others = stretches.indices.filter { $0 != index }.map { other in
                Self.any(stretches[other].stretch.pick.missing(key) + [
                    Self.precedes(other, index, in: stretches),
                    Self.notAfter(node, stretches[other].stretch.start)
                ])
            }
            let after = Self.formulas(stretch.pick.picking(key) + Self.notAfter(stretch.end, node))
            points.append(PersonalPoint(node: node, origin: origins.after, condition: .all(after + others)))
            points.append(inside(node, origins, of: key, read: interior.origin(of: node, inside: origins)))
        }
        
        return points
    }
    
    /// The alternatives `personal(at:in:)` gives, each with its origin, the ways it holds as differences alone, and the
    /// rest of its condition: inside a lived stretch the course there, on one course with each entry read inside it
    /// whose origin `isHeld`, and `.always` outside every one. The point is read without being entered
    /// (`LivedStretchInterior.read(_:inside:)`). `nil` where the ways number more than the `stage_choices` limit, which
    /// is then recorded.
    func placements(
        at node: Int,
        in key: StageKey,
        orderedWith isHeld: (Int) -> Bool
    ) -> [(origin: Int, alternatives: [[TimeAtom]], condition: TimeFormula)]? {
        placed(at: node, in: key, orderedWith: isHeld)?.map { placement in
            (origin: placement.origin, alternatives: placement.alternatives, condition: placement.condition)
        }
    }
    
    /// The node that is the point of a lapse in the stage, the first instant at which the stage has the personal time
    /// the node `lapse` reads from the origin the start `start` reads, and the ways it is, each with what it holds as
    /// differences alone and the rest of its condition: the stage holds both, each reads one of its placements, the two
    /// on one course inside one lived stretch, and no instant before the point has that personal time. Without a lived
    /// stretch it is `lapse`. `nil` where the ways number more than the `stage_choices` limit, which is then recorded.
    func lapsePoint(
        of lapse: Int,
        start: Int,
        in key: StageKey,
        orderedWith isHeld: (Int) -> Bool
    ) -> (node: Int, ways: [(alternatives: [[TimeAtom]], condition: TimeFormula)])? {
        guard let frame = frames[key], !frame.stretches.isEmpty else {
            return (node: lapse, ways: [(alternatives: [holding(key, from: start, to: lapse)], condition: .always)])
        }
        
        let point = table.makeNode()
        guard
            let starts = placed(at: start, in: key, orderedWith: isHeld),
            let points = placed(at: point, in: key, orderedWith: isHeld)
        else {
            return nil
        }
        
        let held = holding(key, from: start, to: point)
        var ways: [(alternatives: [[TimeAtom]], condition: TimeFormula)] = []
        for read in starts {
            let reached = PersonalPoint(node: lapse, origin: read.origin)
            let isEntered = isHeld(read.origin)
            let own = isEntered ? [] : [CourseEntry.point(node: start, origin: read.origin)]
            let first = frame.stretches.map { origins in
                firstness(
                    of: point,
                    reaching: reached,
                    inside: origins,
                    of: key,
                    with: read.inside == origins ? own : [],
                    orderedWith: isHeld
                )
            }
            for placement in points {
                guard let alternatives = Self.product([read.alternatives, placement.alternatives]) else { return nil }
                
                let at = PersonalPoint(node: point, origin: placement.origin)
                var condition = [
                    read.condition,
                    placement.condition,
                    at.isAtMost(reached, isStrict: false).formula,
                    reached.isAtMost(at, isStrict: false).formula
                ] + first
                if !isEntered, let origins = read.inside, placement.inside == origins {
                    condition.append(Self.ordered(
                        .point(node: point, origin: placement.origin),
                        after: .point(node: start, origin: read.origin),
                        inside: origins.stretch
                    ))
                }
                ways.append((alternatives: alternatives.map { $0 + held }, condition: .all(condition)))
            }
        }
        
        return (node: point, ways: ways)
    }
    
    /// The personal origins a stop of the stage's reading in `branch` may read, each where its condition holds, at or
    /// after every lived stretch the stage holds: its origin where it holds none, or the origin after the stretch every
    /// other it holds precedes.
    func lastOrigins(of key: StageKey, in branch: String?) -> [(origin: Int, condition: TimeFormula)] {
        guard let frame = frame(of: key, in: branch) else { return [] }
        
        let stretches = frame.stretches
        let none = TimeFormula.all(stretches.map { Self.any($0.stretch.pick.missing(key)) })
        var origins = [(origin: frame.origin, condition: none)]
        for (index, after) in stretches.enumerated() {
            let others = stretches.indices.filter { $0 != index }.map { other in
                Self.any(stretches[other].stretch.pick.missing(key) + [Self.precedes(other, index, in: stretches)])
            }
            let picked = Self.formulas(after.stretch.pick.picking(key))
            origins.append((origin: after.after, condition: .all(picked + others)))
        }
        
        return origins
    }
    
    /// Where the stage's reading in `branch` holds the lived stretch at `index` of its stretches, personal time grows
    /// over it by a length lasting `range`, and by none where it lasts no world time, as it has one value at an
    /// instant; the origin before it is the reading's where no other stretch the stage holds precedes it, and else the
    /// origin after the one each other preceding it precedes; and no stretch after it among the reading's that the
    /// stage holds overlaps it.
    func stretching(
        _ key: StageKey,
        in branch: String?,
        at index: Int,
        lasting range: DistanceRange
    ) -> TimeConstraint {
        guard let frame = frame(of: key, in: branch) else { return .never }
        
        let stretches = frame.stretches
        let origins = stretches[index]
        let others = stretches.indices.filter { $0 != index }
        let link = DifferenceLink(
            from: origins.after,
            to: origins.stretch.end,
            baseFrom: origins.before,
            baseTo: origins.stretch.start,
            range: range
        )
        var before = [TimeFormula.all(Self.formulas(Self.equal(origins.before, frame.origin)) + others.map { other in
            Self.any(stretches[other].stretch.pick.missing(key) + [Self.precedes(index, other, in: stretches)])
        })]
        for other in others {
            let atoms = Self.equal(origins.before, stretches[other].after) + stretches[other].stretch.pick.picking(key)
                + Self.precedes(other, index, in: stretches)
            before.append(.all(Self.formulas(atoms) + others.filter { $0 != other }.map { between in
                Self.any(stretches[between].stretch.pick.missing(key) + [
                    Self.precedes(between, other, in: stretches),
                    Self.precedes(index, between, in: stretches)
                ])
            }))
        }
        let apart = others.filter { $0 > index }.map { other in
            Self.any(stretches[other].stretch.pick.missing(key) + [
                Self.precedes(index, other, in: stretches),
                Self.precedes(other, index, in: stretches)
            ])
        }
        let lasting = Self.any([
            [.difference(from: origins.stretch.end, to: origins.stretch.start, most: Bound(0, isStrict: true))],
            Self.equal(origins.before, origins.after)
        ])
        let held = TimeFormula.all(
            Self.formulas(origins.stretch.pick.picking(key) + [.link(link)]) + [lasting, .any(before)] + apart
        )
        let missing = origins.stretch.pick.missing(key)
        
        return TimeConstraint(formula: missing.isEmpty ? held : .any([Self.any(missing), held]))
    }
    
    /// Where no instant of `window`, read in the stage's reading, or from its origin alone where it is not in the
    /// stage, has a personal time in `held`, each form a constraint of its own: that reading over each segment of the
    /// stage outside its lived stretches, from the segment's origin; and inside each stretch the stage holds, a split
    /// of the course that holds no instant of the window, the course short of the start before it and at or past an end
    /// from it on wherever it holds one.
    func misses(
        _ window: StageWindow,
        in key: StageKey,
        _ held: PersonalStretch,
        reader: TimeFormReader
    ) -> [DefinitionalForm] {
        func missed(_ bounded: StageWindow) -> DefinitionalForm {
            bounded.misses(held, reader: reader)
        }
        guard let frame = frames[key], !frame.stretches.isEmpty, window.isInStage else { return [missed(window)] }
        
        var forms = segments(of: frame, in: key).map { segment in
            segment.ways.reduce(DefinitionalForm(TimeConstraint(formula: Self.any(segment.absent)))) { form, way in
                let bounded = window.narrowed(after: segment.lowers, before: way.uppers, from: segment.origin)
                
                return form.or(DefinitionalForm(TimeConstraint(way.atoms)).and(missed(bounded)))
            }
        }
        for origins in frame.stretches {
            let split = split(inside: origins, of: key, isGapped: !window.isInterval)
            let stretch = origins.stretch
            let before = window.narrowed(
                after: [(node: stretch.start, isInclusive: false)],
                before: [(node: split.before.node, isInclusive: false)],
                from: origins.before
            ).emptiness(reader: reader)
            let after = window.narrowed(
                after: [(node: split.after.node, isInclusive: true)],
                before: [(node: stretch.end, isInclusive: false)],
                from: origins.after
            ).emptiness(reader: reader)
            let gap = split.before.node == split.after.node ? DefinitionalForm(.always) : window.narrowed(
                after: [(node: split.before.node, isInclusive: true)],
                before: [(node: split.after.node, isInclusive: false)],
                from: origins.before
            ).emptiness(reader: reader)
            let ways = held.start.readings.enumerated().map { index, start in
                var whole = TimeConstraint.never
                var reached = TimeConstraint.never
                for end in held.ends(from: index) {
                    let past = end.reading.map { $0.isAtMost(split.after, isStrict: false) } ?? .always
                    if held.isEndedEarlier {
                        whole = whole.or(end.given.and(PersonalPoint.compare(end.reading, start)))
                        reached = reached.or(end.given.and(past))
                    } else {
                        reached = reached.or(end.given.and(PersonalPoint.compare(start, end.reading)).and(past))
                    }
                }
                let short = start.map { split.before.isAtMost($0, isStrict: true) } ?? .never
                
                return DefinitionalForm(whole).or(
                    before.or(DefinitionalForm(short)).and(after.or(DefinitionalForm(reached)))
                )
            }
            let read = ways.reduce(DefinitionalForm(.never)) { $0.or($1) }
            let missing = TimeConstraint(formula: Self.any(stretch.pick.missing(key))).or(held.start.absent)
            let course = DefinitionalForm(TimeConstraint(formula: split.course))
            forms.append(DefinitionalForm(window.crossing.or(missing)).or(course.and(gap).and(read)))
        }
        
        return forms
    }
    
    // MARK: - Private
    /// Where the stop belongs to the stage.
    private func belonging(_ stop: StageStop, to key: StageKey) -> TimeFormula {
        guard stops[stop]?.contains(key) == true else { return .never }
        
        return .all((stopPicks[stop]?.picking(key) ?? []).map { .atom($0) })
    }
    
    /// The line of the stage's reading in `branch` among `stages`, all those of its course: the others of the branch
    /// are in its past where they do not continue it.
    private func line(of key: StageKey, in branch: String?, on stages: [String?: Set<StageKey>]) -> StageLine {
        var past = stages.mapValues { $0.reduce(into: [StageKey: TimeFormula]()) { $0[$1] = .always } }
        for later in stages[branch] ?? [] {
            let isBefore = (predecessors[branch]?[later]?[key] ?? .never).negation()
            past[branch]?[later] = isBefore.isNever ? nil : isBefore
        }
        
        return StageLine(condition: .always, stages: stages, past: past)
    }
    
    /// The entity's stages that have a reading in `branch`.
    private func stages(of entity: String, in branch: String?) -> [StageKey] {
        (stagesOfEntity[entity] ?? []).filter { readings[branch]?[$0] != nil }
    }
    
    /// Whether `stages`, all an entity has in `branch`, follow one another in one line: at most one starts anew, and
    /// each other is `from` one stop alone, held there, that no other is `from`. As a reading has one stop at most and
    /// none continues itself, each then has one next stage at most, and none is apart.
    private func follows(_ stages: [StageKey], in branch: String?) -> Bool {
        let stops = stages.compactMap { froms[$0] }
        
        return stops.count >= stages.count - 1
            && stops.allSatisfy { $0.count == 1 && holders[$0[0].event]?.contains(branch) == true }
            && Set(stops.flatMap { $0 }).count == stops.count
    }
    
    /// Where the later stage `later` continues `key` through any number of starts, read by their ranks alone where the
    /// entity's stages in `branch` follow one another in one line, as a rank grows along it; `nil` where they do not,
    /// or have no ranks.
    private func ranking(_ key: StageKey, before later: StageKey, in branch: String?) -> TimeFormula? {
        guard
            courses[branch]?.contains(key.entity) == true,
            let rank = ranks[branch]?[key],
            let laterRank = ranks[branch]?[later]
        else {
            return nil
        }
        guard froms[key] != nil else { return .always }
        
        return .atom(.difference(from: laterRank, to: rank, most: Bound(0, isStrict: true)))
    }
    
    /// Where the reading of `later` in `branch` continues that of `key` in the map's first `branch` read, through any
    /// number of starts, each stop read in the branch `readBranch(ofStop:from:)` gives.
    private func reaching(_ key: StageKey, from later: StageKey, in branch: String?) -> TimeFormula {
        var known: [String?: [StageKey: TimeFormula]] = [:]
        // A way back to a reading on it makes a stage continue itself, which no history has
        // (`ordering(ofStartOf:in:)`).
        var isOpen: [String?: Set<StageKey>] = [:]
        func reached(_ stage: StageKey, in read: String?) -> TimeFormula {
            if let found = known[read]?[stage] {
                return found
            }
            guard isOpen[read, default: []].insert(stage).inserted else { return .never }
            
            var result = TimeFormula.never
            for stop in froms[stage] ?? [] where !result.isAlways {
                guard let other = readBranch(ofStop: stop.event, from: read).first else { continue }
                
                for earlier in stops[stop] ?? [] where !result.isAlways {
                    let isKey = earlier == key && other == branch
                    let rest = isKey ? TimeFormula.always : reached(earlier, in: other)
                    result = .any([result, .all([belonging(stop, to: earlier), rest])])
                }
            }
            isOpen[read]?.remove(stage)
            if ranks[read]?[stage] == nil {
                known[read, default: [:]][stage] = result
            }
            
            return result
        }
        
        return reached(later, in: branch)
    }
    
    /// The placements `placements(at:in:orderedWith:)` gives, each with the lived stretch it lies inside.
    private func placed(
        at node: Int,
        in key: StageKey,
        orderedWith isHeld: (Int) -> Bool
    ) -> [Placed]? {
        guard let frame = frames[key] else { return [] }
        
        let stretches = frame.stretches
        let factors = stretches.map { $0.stretch.pick.missing(key) + [Self.notAfter(node, $0.stretch.start)] }
        guard let first = Self.product(factors) else { return nil }
        
        var placements: [Placed] = [(origin: frame.origin, alternatives: first, condition: .always, inside: nil)]
        for (index, origins) in stretches.enumerated() {
            let stretch = origins.stretch
            let others = stretches.indices.filter { $0 != index }.map { other in
                stretches[other].stretch.pick.missing(key) + [
                    Self.precedes(other, index, in: stretches),
                    Self.notAfter(node, stretches[other].stretch.start)
                ]
            }
            let reached = stretch.pick.picking(key) + Self.notAfter(stretch.end, node)
            guard let ways = Self.product([[reached]] + others) else {
                return nil
            }
            
            placements.append((origin: origins.after, alternatives: ways, condition: .always, inside: nil))
            let inside = stretch.pick.picking(key) + [
                .difference(from: node, to: stretch.start, most: Bound(0, isStrict: true)),
                .difference(from: stretch.end, to: node, most: Bound(0, isStrict: true))
            ]
            let read = interior.read(node, inside: origins)
            let point = self.inside(
                node,
                origins,
                of: key,
                read: (origin: read.origin, earlier: read.earlier.filter { isHeld($0.lower.origin) })
            )
            placements.append(
                (origin: point.origin, alternatives: [inside], condition: point.condition, inside: origins)
            )
        }
        
        return placements
    }
    
    /// Where no instant of the stage before `point` has the personal time `reached` from the start of the stretch to
    /// its end, where the stage holds the stretch: the personal time at its start is below it where the start lies
    /// before `point`, and so is the course's lower bound at each entry read inside it whose origin `isHeld`, and at
    /// each of `own`, read there and entered nowhere, where the entry lies inside the stretch before `point`.
    private func firstness(
        of point: Int,
        reaching reached: PersonalPoint,
        inside origins: LivedStretchOrigins,
        of key: StageKey,
        with own: [CourseEntry],
        orderedWith isHeld: (Int) -> Bool
    ) -> TimeFormula {
        let stretch = origins.stretch
        let missing = stretch.pick.missing(key).map { TimeFormula.all(Self.formulas($0)) }
        let start = PersonalPoint(node: stretch.start, origin: origins.before)
        var below = [TimeFormula.any(missing + [Self.below(start, reached, before: point)])]
        for entry in interior.entries(inside: origins).filter({ isHeld($0.lower.origin) }) + own {
            let lower = entry.lower
            var outside: [TimeFormula] = []
            if case .point = entry {
                outside = [Self.any([Self.notAfter(lower.node, stretch.start), Self.notAfter(stretch.end, lower.node)])]
            }
            below.append(.any(missing + outside + [Self.below(lower, reached, before: point)]))
        }
        
        return .all(below)
    }
    
    /// `point` lies no later than the instant of `read`, or the personal time `read` gives is below `reached`.
    private static func below(_ read: PersonalPoint, _ reached: PersonalPoint, before point: Int) -> TimeFormula {
        .any([.all(formulas(notAfter(point, read.node))), read.isAtMost(reached, isStrict: true).formula])
    }
    
    /// Reads the lived stretch of each participant entry with `lived`, with the stages the entry may mean and, where
    /// it may mean more than one, its pick node; then gives each reading of a stage the entry may mean, in each branch
    /// the event holds in, the stretch and the personal origins before and after it.
    private mutating func readStretches(of canon: Canon, entities: [String], table: PointTable) {
        for record in canon.records {
            guard case let .event(event) = record.form else { continue }
            
            for (index, participant) in (event.participants ?? []).enumerated() {
                guard let lived = participant.lived else { continue }
                
                let reference = EventReference(participant, at: index, in: record.id, table: table)
                stretches[record.id, default: [:]][index] = LivedStretch(
                    event: record.id,
                    entry: index,
                    start: reference.from,
                    end: reference.to,
                    span: lived,
                    pick: pick(by: reference)
                )
            }
        }
        guard !stretches.isEmpty else { return }
        
        let ordered = stretches.keys.sorted().flatMap { event in
            (stretches[event] ?? [:]).sorted { $0.key < $1.key }.map(\.value)
        }
        for branch in branches {
            for key in entities.flatMap({ stagesOfEntity[$0] ?? [] }) {
                guard let frame = readings[branch]?[key] else { continue }
                
                let held = ordered.filter { stretch in
                    stretch.pick.stages.contains(key) && holders[stretch.event]?.contains(branch) == true
                }
                guard !held.isEmpty else { continue }
                
                readings[branch]?[key] = StageFrame(
                    start: frame.start,
                    stop: frame.stop,
                    origin: frame.origin,
                    stretches: held.map { stretch in
                        LivedStretchOrigins(stretch: stretch, before: table.makeNode(), after: table.makeNode())
                    }
                )
            }
        }
    }
    
    /// The segments of the stage's reading outside its lived stretches: before every one it holds, from its origin;
    /// and after each it holds, from the origin after it, none where it does not hold that one. A segment reaches to
    /// the start of the first stretch after it the stage holds, so it holds no instant past the start of one of its
    /// `ways`, each a stretch held after it or none; a way past the first holds that segment, too.
    private func segments(of frame: StageFrame, in key: StageKey) -> [(
        origin: Int,
        absent: [[TimeAtom]],
        lowers: [StageWindow.Edge],
        ways: [(atoms: [TimeAtom], uppers: [StageWindow.Edge])]
    )] {
        let stretches = frame.stretches
        let held = stretches.map { $0.stretch.pick.picking(key) }
        var ways = stretches.indices.map { index in
            (atoms: held[index], uppers: [(node: stretches[index].stretch.start, isInclusive: true)])
        }
        if !held.contains(where: \.isEmpty) {
            ways.append((atoms: [], uppers: []))
        }
        var segments = [(origin: frame.origin, absent: [[TimeAtom]](), lowers: [StageWindow.Edge](), ways: ways)]
        for (index, origins) in stretches.enumerated() {
            let later = stretches.indices.filter { $0 != index }.map { other in
                (
                    atoms: held[other] + Self.precedes(index, other, in: stretches),
                    uppers: [(node: stretches[other].stretch.start, isInclusive: true)]
                )
            }
            segments.append((
                origin: origins.after,
                absent: origins.stretch.pick.missing(key),
                lowers: [(node: origins.stretch.end, isInclusive: true)],
                ways: later + [(atoms: [], uppers: [])]
            ))
        }
        
        return segments
    }
    
    /// A new split of the course inside the stretch (`LivedStretchInterior`): the course before its start, read from
    /// one origin, and from its end on, read from another; and where it is one, its stage holds the stretch, it lies
    /// inside the stretch, starting no later than it ends, the course before it is at least the personal time at the
    /// stretch's start and from it on at most that at the end, and it lies on one course with each entry read before.
    /// A split for a window of one interval starts where it ends: a gap that holds no instant of an interval lies
    /// before or after it, and closing it there leaves the course before and after free.
    private func split(
        inside origins: LivedStretchOrigins,
        of key: StageKey,
        isGapped: Bool
    ) -> (before: PersonalPoint, after: PersonalPoint, course: TimeFormula) {
        let stretch = origins.stretch
        let read = interior.split(inside: origins, isGapped: isGapped)
        let first = read.split.upper.value
        let last = read.split.lower
        let bounds = Self.formulas(
            stretch.pick.picking(key) + Self.notAfter(stretch.start, first.node) + Self.notAfter(first.node, last.node)
                + Self.notAfter(last.node, stretch.end)
        ) + [
            PersonalPoint(node: stretch.start, origin: origins.before).isAtMost(first, isStrict: false).formula,
            last.isAtMost(PersonalPoint(node: stretch.end, origin: origins.after), isStrict: false).formula
        ]
        let ordered = read.earlier.map { Self.ordered(read.split, after: $0, inside: stretch) }
        
        return (before: first, after: last, course: .all(bounds + ordered))
    }
    
    /// The personal time of `node` inside the stretch, read from the origin `read` gives: between those at its start
    /// and end, and on one course with each entry `read` gives as read inside it before (`ordered(_:after:inside:)`).
    private func inside(
        _ node: Int,
        _ origins: LivedStretchOrigins,
        of key: StageKey,
        read: (origin: Int, earlier: [CourseEntry])
    ) -> PersonalPoint {
        let stretch = origins.stretch
        let point = PersonalPoint(node: node, origin: read.origin)
        let ordered = read.earlier.map { earlier in
            Self.ordered(.point(node: node, origin: read.origin), after: earlier, inside: stretch)
        }
        let bounds = Self.formulas(stretch.pick.picking(key) + [
            .difference(from: node, to: stretch.start, most: Bound(0, isStrict: true)),
            .difference(from: stretch.end, to: node, most: Bound(0, isStrict: true))
        ]) + [
            PersonalPoint(node: stretch.start, origin: origins.before).isAtMost(point, isStrict: false).formula,
            point.isAtMost(PersonalPoint(node: stretch.end, origin: origins.after), isStrict: false).formula
        ]
        
        return PersonalPoint(node: node, origin: read.origin, condition: .all(bounds + ordered))
    }
    
    /// Where `entry`, read inside the stretch after `earlier`, lies on one non-decreasing course with it: wherever one
    /// bounds the course from below and the other from above, the lower is at most the upper, by which of the two meet
    /// (`CourseEntry.meets(_:)`), one way for each. Two points meet one way or both, as each bounds the course at its
    /// own instant both ways; a split bounds it from above only before its start, so with it they meet one way or
    /// none. An earlier point outside the stretch is on no course there.
    private static func ordered(
        _ entry: CourseEntry,
        after earlier: CourseEntry,
        inside stretch: LivedStretch
    ) -> TimeFormula {
        var alternatives = [
            TimeFormula.all([.atom(entry.meets(earlier)), .atom(earlier.misses(entry)), entry.isBelow(earlier)]),
            .all([.atom(earlier.meets(entry)), .atom(entry.misses(earlier)), earlier.isBelow(entry)])
        ]
        if case .point = entry, case .point = earlier {
            alternatives.append(.all([
                .atom(entry.meets(earlier)),
                .atom(earlier.meets(entry)),
                entry.isBelow(earlier),
                earlier.isBelow(entry)
            ]))
        } else {
            alternatives.append(.all([.atom(entry.misses(earlier)), .atom(earlier.misses(entry))]))
        }
        guard case let .point(node, _) = earlier else { return .any(alternatives) }
        
        return .any([any([notAfter(node, stretch.start), notAfter(stretch.end, node)])] + alternatives)
    }
    
    /// Of two lived stretches of a reading, by index, the first precedes the second: it ends no later than the second
    /// starts, and where each ends no later than the other starts, both lying at one instant, the first by index.
    private static func precedes(_ first: Int, _ second: Int, in stretches: [LivedStretchOrigins]) -> [TimeAtom] {
        let earlier = stretches[first].stretch
        let later = stretches[second].stretch
        let atoms = notAfter(earlier.end, later.start)
        guard first > second else { return atoms }
        
        return atoms + [.difference(from: later.end, to: earlier.start, most: Bound(0, isStrict: true))]
    }
    
    /// `node` lies no later than `other`.
    private static func notAfter(_ node: Int, _ other: Int) -> [TimeAtom] {
        [.difference(from: other, to: node, most: Bound(0))]
    }
    
    private static func equal(_ first: Int, _ second: Int) -> [TimeAtom] {
        notAfter(first, second) + notAfter(second, first)
    }
    
    /// Every way of taking one alternative of each factor, its atoms joined; `nil` where they number more than the
    /// `stage_choices` limit, which is then recorded, as each way picks, for each lived stretch, a stage its entry
    /// means or a place of the node before or after it.
    private static func product(_ factors: [[[TimeAtom]]]) -> [[TimeAtom]]? {
        var count = 1
        for factor in factors {
            let product = count.multipliedReportingOverflow(by: factor.count)
            count = product.overflow ? .max : product.partialValue
        }
        guard ResourceLimits.current.allows(count, within: .stageChoices) else { return nil }
        
        return factors.reduce([[]]) { ways, factor in ways.flatMap { way in factor.map { way + $0 } } }
    }
    
    /// The lines of the graph, each where the stops are picked as one of the choices that give it: always where it is
    /// the reading's only line.
    private static func lines(
        of graph: StageGraph,
        picks: [StageStop: StagePick]
    ) -> [String?: [StageKey: [StageLine]]] {
        graph.lines.mapValues { readings in
            readings.mapValues { lines in
                lines.map { line in
                    let ways = line.choices.map { choice in
                        TimeFormula.all(choice.sorted { $0.key < $1.key }.flatMap { stop, stage in
                            formulas(picks[stop]?.picking(stage) ?? [])
                        })
                    }
                    
                    return StageLine(
                        condition: lines.count == 1 ? .always : .any(ways),
                        stages: line.stages,
                        past: line.past.mapValues { $0.reduce(into: [:]) { $0[$1] = .always } }
                    )
                }
            }
        }
    }
    
    private static func formulas(_ atoms: [TimeAtom]) -> [TimeFormula] {
        atoms.map { .atom($0) }
    }
    
    private static func any(_ alternatives: [[TimeAtom]]) -> TimeFormula {
        .any(alternatives.map { .all(formulas($0)) })
    }
    
    /// By stop, the ways of `stopChoices` from each stop's candidates, and the candidates each keeps in some way of
    /// every stop: stops that hold in a shared branch and may belong to a shared stage are chosen together, as a stage
    /// has at most one stop. A stop's ways are those of the stops before it in its group and itself, so a record's
    /// constraint reads no stop after it. Past `stage_choices` combinations of one group, each of its stops is chosen
    /// alone.
    private static func stopChoices(
        of candidates: [StageStop: [StageKey]],
        holders: [String: [String?]]
    ) -> (choices: [StageStop: [[StageStop: StageKey]]], candidates: [StageStop: [StageKey]]) {
        func isShared(_ stop: StageStop, _ other: StageStop) -> Bool {
            let held = holders[stop.event] ?? []
            
            return holders[other.event]?.contains { held.contains($0) } == true
        }
        func mayMeet(_ stop: StageStop, _ other: StageStop) -> Bool {
            isShared(stop, other) && candidates[stop]?.contains { candidates[other]?.contains($0) == true } == true
        }
        
        var choices: [StageStop: [[StageStop: StageKey]]] = [:]
        var kept = candidates
        var left = candidates.keys.sorted()
        while !left.isEmpty {
            var group = [left.removeFirst()]
            var index = 0
            while index < group.count {
                let joined = left.filter { mayMeet(group[index], $0) }
                group += joined
                left.removeAll { joined.contains($0) }
                index += 1
            }
            group.sort()
            
            var isWithin = group.count > 1
            var count = 1
            for stop in group where isWithin {
                let product = count.multipliedReportingOverflow(by: candidates[stop]?.count ?? 0)
                count = product.overflow ? .max : product.partialValue
                isWithin = ResourceLimits.current.allows(count, within: .stageChoices)
            }
            guard isWithin else {
                for stop in group {
                    choices[stop] = (candidates[stop] ?? []).map { [stop: $0] }
                }
                continue
            }
            
            var ways: [[StageStop: StageKey]] = [[:]]
            for stop in group {
                ways = ways.flatMap { way in
                    (candidates[stop] ?? []).compactMap { key in
                        guard !way.contains(where: { $0.value == key && isShared($0.key, stop) }) else { return nil }
                        
                        return way.merging([stop: key]) { first, _ in first }
                    }
                }
                choices[stop] = ways
            }
            for stop in group {
                kept[stop] = (candidates[stop] ?? []).filter { key in ways.contains { $0[stop] == key } }
            }
        }
        
        return (choices: choices, candidates: kept)
    }
    
    /// Whether a later stage may continue itself through starts, some stage each stop may belong to taken for it.
    private static func mayContinueItself(
        _ laterStages: [StageKey],
        froms: [StageKey: [StageStop]],
        stops: [StageStop: [StageKey]]
    ) -> Bool {
        // By stage, the later stages that may continue it.
        var successors: [StageKey: Set<StageKey>] = [:]
        for later in laterStages {
            for stop in froms[later] ?? [] {
                for stage in stops[stop] ?? [] {
                    successors[stage, default: []].insert(later)
                }
            }
        }
        var reached: Set<StageKey> = []
        for start in laterStages {
            var pending = Array(successors[start] ?? [])
            var visited: Set<StageKey> = []
            while let stage = pending.popLast() {
                guard stage != start else { return true }
                guard !reached.contains(stage), visited.insert(stage).inserted else { continue }
                
                pending += successors[stage] ?? []
            }
            reached.insert(start)
        }
        
        return false
    }
}
