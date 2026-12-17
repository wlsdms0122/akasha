//
//  StageMap.swift
//  Akasha
//

/// The stages of the world's entities and the nodes of their readings, read once from every record's `exists` effects,
/// so the constraints each record makes name the same nodes. A reading is a stage read in one branch, its stop and
/// origin nodes of its own. Where no stage may split or merge, the readings that reach one root are one course, each on
/// the line of every other; else `StageGraph` reads each line. Rank nodes keep a reading out of its own predecessors.
struct StageMap {
    // MARK: - Property
    private(set) var branch: String?
    /// Every branch of the world in ascending code point order, or `nil` alone in a world without branches.
    let branches: [String?]
    /// By branch and then stage, the reading of each stage in the branch.
    private var readings: [String?: [StageKey: StageFrame]]
    /// Each entity's stages: its first stages, then its later ones, each in ascending order of their events' ids.
    private let stagesOfEntity: [String: [StageKey]]
    /// By event, the branches it holds in, in the order of `branches`.
    private let holders: [String: [String?]]
    /// By the stop's event and then its entity, the stages the stop may belong to, one stage in every branch its event
    /// holds in.
    private let stops: [String: [String: [StageKey]]]
    /// By the stop's event and then its entity, the ways it and the stops before it that may share a stage with it
    /// belong to stages, no stage holding two of them in a shared branch: each by stop, the stage it belongs to.
    private let stopChoices: [String: [String: [[String: StageKey]]]]
    /// By branch, the stop's event and its entity, the node the origin of the stop's reading there is bound to, which
    /// a start continuing the stop reads.
    private let lags: [String?: [String: [String: Int]]]
    /// By branch, the stop's event and its entity, the node the rank of the stop's reading there is bound to, which a
    /// start continuing the stop ranks after, for an entity whose stages may continue themselves.
    private let stopRanks: [String?: [String: [String: Int]]]
    /// By event and then entity, the stage a start in the event begins.
    private let starts: [String: [String: StageKey]]
    /// By later stage, the events of the stops its start is `from`, in the order recorded.
    private let froms: [StageKey: [String]]
    /// By the event of a stop and then its entity, the later stages whose starts are `from` it, in the order recorded.
    private let continuations: [String: [String: [StageKey]]]
    /// By branch and then stage, the rank node of the stage's reading there, for an entity whose stages may continue
    /// themselves.
    private let ranks: [String?: [StageKey: Int]]
    /// By entity whose stages may split or merge, the lines of its readings.
    private let graphs: [String: StageGraph]
    /// By event and then entry index, the lived stretch of each participant entry with `lived`.
    private var stretches: [String: [Int: LivedStretch]] = [:]
    private let interior: LivedStretchInterior
    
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
        var named: [String: [(event: String, stage: String?)]] = [:]
        var continued: [String: [String: Set<String>]] = [:]
        var froms: [StageKey: [String]] = [:]
        var continuations: [String: [String: [StageKey]]] = [:]
        var holders: [String: [String?]] = [:]
        for record in canon.records {
            if case .entity = record.form {
                entities.append(record.id)
            }
            guard case let .event(event) = record.form else { continue }
            
            holders[record.id] = branches.filter { event.holds(in: $0) }
            for effect in event.effects ?? [] {
                guard case let .exists(entity, change) = effect else { continue }
                
                switch change {
                case .firstStart:
                    firsts[entity, default: []].append(record.id)
                    starts[record.id, default: [:]][entity] = StageKey(entity: entity, start: record.id)
                    
                case let .stop(stage):
                    named[entity, default: []].append((event: record.id, stage: stage))
                    
                case let .laterStart(from, _):
                    let key = StageKey(entity: entity, start: record.id)
                    laters[entity, default: []].append(record.id)
                    starts[record.id, default: [:]][entity] = key
                    for stop in from {
                        continued[entity, default: [:]][stop, default: []].insert(record.id)
                        continuations[stop, default: [:]][entity, default: []].append(key)
                    }
                    froms[key] = from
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
        
        var stops: [String: [String: [StageKey]]] = [:]
        var stopChoices: [String: [String: [[String: StageKey]]]] = [:]
        var lags: [String?: [String: [String: Int]]] = [:]
        var stopped: [String?: Set<StageKey>] = [:]
        for entity in entities {
            let line = stagesOfEntity[entity] ?? []
            let stopsOfEntity = named[entity] ?? []
            var candidatesOfStop: [String: [StageKey]] = [:]
            for (event, stage) in stopsOfEntity {
                let held = holders[event] ?? []
                let successors = continued[entity]?[event] ?? []
                var candidates = line
                if let stage {
                    candidates = [StageKey(entity: entity, start: stage)]
                } else {
                    // A reading has one stop, so a stage another stop of a shared branch names is not this one's; and
                    // a stage started `from` this stop is not the one it ends.
                    let taken = Set(stopsOfEntity.compactMap { other in
                        other.event != event && holders[other.event]?.contains { held.contains($0) } == true
                            ? other.stage
                            : nil
                    })
                    candidates.removeAll { key in
                        key.start.map { taken.contains($0) || successors.contains($0) } ?? false
                    }
                }
                // A stop belongs to one stage in every branch its event holds in.
                candidates.removeAll { key in !held.allSatisfy { isIn(key, $0) } }
                candidatesOfStop[event] = candidates
            }
            let chosen = Self.stopChoices(of: candidatesOfStop, holders: holders)
            for (event, choices) in chosen.choices {
                let candidates = chosen.candidates[event] ?? []
                stops[event, default: [:]][entity] = candidates
                stopChoices[event, default: [:]][entity] = choices
                for branch in holders[event] ?? [] {
                    lags[branch, default: [:]][event, default: [:]][entity] = table.makeNode()
                    stopped[branch, default: []].formUnion(candidatesOfStop[event] ?? [])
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
        
        var ranks: [String?: [StageKey: Int]] = [:]
        var stopRanks: [String?: [String: [String: Int]]] = [:]
        var graphs: [String: StageGraph] = [:]
        for entity in entities {
            let stages = stagesOfEntity[entity] ?? []
            let laterStages = stages.filter { froms[$0] != nil }
            guard !laterStages.isEmpty else { continue }
            
            if Self.mayContinueItself(laterStages, froms: froms, stops: stops) {
                for branch in branches {
                    for key in stages where isIn(key, branch) {
                        ranks[branch, default: [:]][key] = table.makeNode()
                    }
                }
                for (event, _) in named[entity] ?? [] {
                    for branch in holders[event] ?? [] {
                        stopRanks[branch, default: [:]][event, default: [:]][entity] = table.makeNode()
                    }
                }
            }
            let isSplit = (continued[entity] ?? [:]).values.contains { starts in
                let held = starts.sorted().map { holders[$0] ?? [] }
                
                return held.indices.contains { index in
                    held[(index + 1)...].contains { other in other.contains { held[index].contains($0) } }
                }
            }
            if isSplit || laterStages.contains(where: { (froms[$0]?.count ?? 0) > 1 }) {
                graphs[entity] = StageGraph(
                    stages: stages,
                    branches: branches,
                    froms: froms.filter { $0.key.entity == entity },
                    candidates: stops.compactMapValues { $0[entity] },
                    holders: holders
                )
            }
        }
        
        self.branch = branches[0]
        self.branches = branches
        self.readings = readings
        self.stagesOfEntity = stagesOfEntity
        self.holders = holders
        self.stops = stops
        self.stopChoices = stopChoices
        self.lags = lags
        self.starts = starts
        self.froms = froms
        self.continuations = continuations
        self.ranks = ranks
        self.stopRanks = stopRanks
        self.graphs = graphs
        self.interior = LivedStretchInterior(table: table)
        readStretches(of: canon, entities: entities, table: table)
    }
    
    // MARK: - Public
    /// The same stages, read in `branch`.
    func reading(in branch: String?) -> StageMap {
        var map = self
        map.branch = branch
        
        return map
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
    /// one that holds it. A reference in an event means one stage in every branch the event holds in, and a reference
    /// read at an instant one in `branch`.
    func stages(meant entity: String, stage: String?, at event: String?) -> [StageKey] {
        if let stage {
            return [StageKey(entity: entity, start: stage)]
        }
        guard let event else { return (stagesOfEntity[entity] ?? []).filter { frame(of: $0, in: branch) != nil } }
        
        let start = starts[event]?[entity]
        let stop = stops[event]?[entity]
        if let start, stop == nil {
            return [start]
        }
        if let stop, start == nil {
            return stop
        }
        let held = branches(of: event)
        
        return (stagesOfEntity[entity] ?? []).filter { key in held.allSatisfy { frame(of: key, in: $0) != nil } }
    }
    
    /// Whether the event holds exactly one start or stop of the entity, which gives the stage a reference there means.
    func fixesStage(of entity: String, at event: String) -> Bool {
        (starts[event]?[entity] == nil) != (stops[event]?[entity] == nil)
    }
    
    /// The events of the stops the later stage's start is `from`, in the order recorded; none for a first stage.
    func stops(continuedBy key: StageKey) -> [String] {
        froms[key] ?? []
    }
    
    func stopStages(of entity: String, at event: String) -> [StageKey] {
        stops[event]?[entity] ?? []
    }
    
    /// The ways the stop of `entity` in `event` and the stops before it that may share a stage with it belong to
    /// stages, each by stop, as `stopChoices` holds them.
    func stopChoices(of entity: String, at event: String) -> [[String: StageKey]] {
        stopChoices[event]?[entity] ?? []
    }
    
    func lag(ofStopOf entity: String, at event: String, in branch: String?) -> Int? {
        lags[branch]?[event]?[entity]
    }
    
    /// The line of the stage's reading in `branch`: by branch, the stages whose readings there are on it. `nil` where
    /// it is not known: in a course, a predecessor is one of several stages, or one is reached twice; where the stages
    /// may split or merge, as `StageGraph` gives.
    func line(of key: StageKey) -> [String?: Set<StageKey>]? {
        if let graph = graphs[key.entity] {
            return graph.lines[branch]?[key]
        }
        
        let stages = (stagesOfEntity[key.entity] ?? []).filter { frame(of: $0, in: branch) != nil }
        let roots = stages.filter { isRoot($0, in: branch) }
        var root = roots.first
        var course = stages
        if roots.count != 1 {
            root = self.root(of: key, in: branch, visited: [])
            course = []
            for stage in stages {
                guard let other = self.root(of: stage, in: branch, visited: []) else { return nil }
                
                if other == root {
                    course.append(stage)
                }
            }
        }
        guard var current = root.map({ (key: $0, branch: branch) }) else { return nil }
        
        var line: [String?: Set<StageKey>] = [branch: Set(course)]
        while let predecessor = predecessors(of: current.key, in: current.branch).first {
            guard
                predecessor.stages.count == 1,
                line[predecessor.branch]?.contains(predecessor.stages[0]) != true
            else {
                return nil
            }
            
            current = (key: predecessor.stages[0], branch: predecessor.branch)
            line[current.branch, default: []].insert(current.key)
        }
        
        return line
    }
    
    /// Whether a start in `branch` is `from` a stop there that may belong to the stage, so that the entity out of world
    /// time may read the stage's personal time at its stop.
    func isContinued(_ key: StageKey) -> Bool {
        froms.contains { later, from in
            later.entity == key.entity
                && frame(of: later, in: branch) != nil
                && from.contains { stop in
                    holders[stop]?.contains(branch) == true && stops[stop]?[key.entity]?.contains(key) == true
                }
        }
    }
    
    /// Where the stop in `event` belongs to the stage `key` in `branch`, the rank of its reading there is the stop's,
    /// which the starts continuing it rank after (`ordering(ofStartOf:in:)`); none where the entity's stages cannot
    /// continue themselves.
    func ordering(ofStopOf entity: String, at event: String, as key: StageKey, in branch: String?) -> [TimeAtom] {
        guard let rank = ranks[branch]?[key], let stopRank = stopRanks[branch]?[event]?[entity] else { return [] }
        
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
                let read = readBranch(ofStop: stop, from: branch).first,
                let stopRank = stopRanks[read]?[stop]?[key.entity]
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
            Self.any(origins.stretch.missing(key) + [Self.notAfter(node, origins.stretch.start)])
        }))]
        for (index, origins) in stretches.enumerated() {
            let stretch = origins.stretch
            let others = stretches.indices.filter { $0 != index }.map { other in
                Self.any(stretches[other].stretch.missing(key) + [
                    Self.precedes(other, index, in: stretches),
                    Self.notAfter(node, stretches[other].stretch.start)
                ])
            }
            let after = Self.formulas(stretch.picking(key) + Self.notAfter(stretch.end, node))
            points.append(PersonalPoint(node: node, origin: origins.after, condition: .all(after + others)))
            points.append(inside(node, origins, of: key))
        }
        
        return points
    }
    
    /// The alternatives `personal(at:in:)` gives as differences alone, without the bounds of a point inside a lived
    /// stretch: each with its origin, the ways it holds, and inside a stretch the stretch, its origin there `nil` where
    /// no reader has read the point inside it. `nil` where the ways number more than the `stage_choices` limit, which
    /// is then recorded.
    func placements(
        at node: Int,
        in key: StageKey
    ) -> [(origin: Int?, alternatives: [[TimeAtom]], stretch: LivedStretchOrigins?)]? {
        guard let frame = frames[key] else { return [] }
        
        let stretches = frame.stretches
        let factors = stretches.map { $0.stretch.missing(key) + [Self.notAfter(node, $0.stretch.start)] }
        guard let first = Self.product(factors) else { return nil }
        
        var placements = [(origin: Int?.some(frame.origin), alternatives: first, stretch: LivedStretchOrigins?.none)]
        for (index, origins) in stretches.enumerated() {
            let stretch = origins.stretch
            let others = stretches.indices.filter { $0 != index }.map { other in
                stretches[other].stretch.missing(key) + [
                    Self.precedes(other, index, in: stretches),
                    Self.notAfter(node, stretches[other].stretch.start)
                ]
            }
            guard let ways = Self.product([[stretch.picking(key) + Self.notAfter(stretch.end, node)]] + others) else {
                return nil
            }
            
            placements.append((origin: origins.after, alternatives: ways, stretch: nil))
            placements.append((origin: interior.read(node, inside: origins), alternatives: [stretch.picking(key) + [
                .difference(from: node, to: stretch.start, most: Bound(0, isStrict: true)),
                .difference(from: stretch.end, to: node, most: Bound(0, isStrict: true))
            ]], stretch: origins))
        }
        
        return placements
    }
    
    /// The personal origins a stop of the stage's reading in `branch` may read, each where its condition holds, at or
    /// after every lived stretch the stage holds: its origin where it holds none, or the origin after the stretch every
    /// other it holds precedes.
    func lastOrigins(of key: StageKey, in branch: String?) -> [(origin: Int, condition: TimeFormula)] {
        guard let frame = frame(of: key, in: branch) else { return [] }
        
        let stretches = frame.stretches
        let none = TimeFormula.all(stretches.map { Self.any($0.stretch.missing(key)) })
        var origins = [(origin: frame.origin, condition: none)]
        for (index, after) in stretches.enumerated() {
            let others = stretches.indices.filter { $0 != index }.map { other in
                Self.any(stretches[other].stretch.missing(key) + [Self.precedes(other, index, in: stretches)])
            }
            origins.append((origin: after.after, condition: .all(Self.formulas(after.stretch.picking(key)) + others)))
        }
        
        return origins
    }
    
    /// Where the stage's reading in `branch` holds the lived stretch at `index` of its stretches, personal time grows
    /// over it by a length lasting `range`; the origin before it is the reading's where no other stretch the stage
    /// holds precedes it, and else the origin after the one each other preceding it precedes; and no stretch after
    /// it among the reading's that the stage holds overlaps it.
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
            Self.any(stretches[other].stretch.missing(key) + [Self.precedes(index, other, in: stretches)])
        })]
        for other in others {
            let atoms = Self.equal(origins.before, stretches[other].after) + stretches[other].stretch.picking(key)
                + Self.precedes(other, index, in: stretches)
            before.append(.all(Self.formulas(atoms) + others.filter { $0 != other }.map { between in
                Self.any(stretches[between].stretch.missing(key) + [
                    Self.precedes(between, other, in: stretches),
                    Self.precedes(index, between, in: stretches)
                ])
            }))
        }
        let apart = others.filter { $0 > index }.map { other in
            Self.any(stretches[other].stretch.missing(key) + [
                Self.precedes(index, other, in: stretches),
                Self.precedes(other, index, in: stretches)
            ])
        }
        let held = TimeFormula.all(
            Self.formulas(origins.stretch.picking(key) + [.link(link)]) + [.any(before)] + apart
        )
        let missing = origins.stretch.missing(key)
        
        return TimeConstraint(formula: missing.isEmpty ? held : .any([Self.any(missing), held]))
    }
    
    /// Where no instant of `window`, read in the stage's reading, has a personal time in the stretch that
    /// `StageWindow.misses(from:absent:ends:isEndedEarlier:reader:)` reads, each form a constraint of its own: that
    /// reading over each part of the stage outside its lived stretches, from the part's origin; and inside each
    /// stretch the stage holds, a split of the course, the course short of the start before it and at or past an end
    /// from it on wherever the window holds an instant there.
    func misses(
        _ window: StageWindow,
        in key: StageKey,
        from starts: [PersonalPoint?],
        absent: TimeConstraint,
        ends: [(reading: PersonalPoint?, given: TimeConstraint)],
        isEndedEarlier: Bool,
        reader: TimeFormReader
    ) -> [DefinitionalForm] {
        func missed(_ part: StageWindow) -> DefinitionalForm {
            part.misses(from: starts, absent: absent, ends: ends, isEndedEarlier: isEndedEarlier, reader: reader)
        }
        guard let frame = frames[key], !frame.stretches.isEmpty else { return [missed(window)] }
        
        var forms = parts(of: frame, in: key).map { part in
            part.ways.reduce(DefinitionalForm(TimeConstraint(formula: Self.any(part.absent)))) { form, way in
                let bounded = window.narrowed(after: part.lowers, before: way.uppers, from: part.origin)
                
                return form.or(DefinitionalForm(TimeConstraint(way.atoms)).and(missed(bounded)))
            }
        }
        for origins in frame.stretches {
            let split = split(inside: origins, of: key)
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
            let ways = starts.map { start in
                var whole = TimeConstraint.never
                var reached = TimeConstraint.never
                for end in ends {
                    let past = end.reading.map { $0.isAtMost(split.after, isStrict: false) } ?? .always
                    if isEndedEarlier {
                        whole = whole.or(end.given.and(Self.compare(end.reading, start)))
                        reached = reached.or(end.given.and(past))
                    } else {
                        reached = reached.or(end.given.and(Self.compare(start, end.reading)).and(past))
                    }
                }
                let short = start.map { split.before.isAtMost($0, isStrict: true) } ?? .never
                
                return DefinitionalForm(whole).or(
                    before.or(DefinitionalForm(short)).and(after.or(DefinitionalForm(reached)))
                )
            }
            let held = ways.reduce(DefinitionalForm(.never)) { $0.or($1) }
            let missing = TimeConstraint(formula: Self.any(stretch.missing(key))).or(absent)
            let course = DefinitionalForm(TimeConstraint(formula: split.course))
            forms.append(DefinitionalForm(missing).or(course.and(held)))
        }
        
        return forms
    }
    
    // MARK: - Private
    /// Reads the lived stretch of each participant entry with `lived`, with the stages the entry may mean and, where
    /// it may mean more than one, its pick node; then gives each reading of a stage the entry may mean, in each branch
    /// the event holds in, the stretch and the personal origins before and after it.
    private mutating func readStretches(of canon: Canon, entities: [String], table: PointTable) {
        for record in canon.records {
            guard case let .event(event) = record.form else { continue }
            
            for (index, participant) in (event.participants ?? []).enumerated() {
                guard let lived = participant.lived else { continue }
                
                let stages = stages(meant: participant.entity, stage: participant.stage, at: record.id)
                let start: TimePoint = participant.from == nil
                    ? .event(record.id, .start)
                    : .entry(record.id, index: index, .start)
                let end: TimePoint = participant.to == nil
                    ? .event(record.id, .end)
                    : .entry(record.id, index: index, .end)
                stretches[record.id, default: [:]][index] = LivedStretch(
                    event: record.id,
                    entry: index,
                    start: table.node(start),
                    end: table.node(end),
                    span: lived,
                    stages: stages,
                    pick: stages.count > 1 ? table.makeNode() : nil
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
                
                let held = ordered.filter { $0.stages.contains(key) && holders[$0.event]?.contains(branch) == true }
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
    
    /// The parts of the stage's reading outside its lived stretches: before every one it holds, from its origin; and
    /// after each it holds, from the origin after it, none where it does not hold that one. A part reaches to the start
    /// of the first stretch after it the stage holds, so it holds no instant past the start of one of its `ways`, each
    /// a stretch held after it or none; a way past the first holds that part, too.
    private func parts(of frame: StageFrame, in key: StageKey) -> [(
        origin: Int,
        absent: [[TimeAtom]],
        lowers: [StageWindow.Edge],
        ways: [(atoms: [TimeAtom], uppers: [StageWindow.Edge])]
    )] {
        let stretches = frame.stretches
        let held = stretches.map { $0.stretch.picking(key) }
        var ways = stretches.indices.map { index in
            (atoms: held[index], uppers: [(node: stretches[index].stretch.start, isInclusive: true)])
        }
        if !held.contains(where: \.isEmpty) {
            ways.append((atoms: [], uppers: []))
        }
        var parts = [(origin: frame.origin, absent: [[TimeAtom]](), lowers: [StageWindow.Edge](), ways: ways)]
        for (index, origins) in stretches.enumerated() {
            let later = stretches.indices.filter { $0 != index }.map { other in
                (
                    atoms: held[other] + Self.precedes(index, other, in: stretches),
                    uppers: [(node: stretches[other].stretch.start, isInclusive: true)]
                )
            }
            parts.append((
                origin: origins.after,
                absent: origins.stretch.missing(key),
                lowers: [(node: origins.stretch.end, isInclusive: true)],
                ways: later + [(atoms: [], uppers: [])]
            ))
        }
        
        return parts
    }
    
    /// A new split of the course inside the stretch (`LivedStretchInterior`): the course before it, read from one
    /// origin, and from it on, read from another; and where it is one, its stage holds the stretch, it lies at or past
    /// the stretch's start and at or before its end, the course before it is at least the personal time at the start
    /// and from it on at most that at the end, and it lies on one course with each entry read inside it before.
    private func split(
        inside origins: LivedStretchOrigins,
        of key: StageKey
    ) -> (before: PersonalPoint, after: PersonalPoint, course: TimeFormula) {
        let stretch = origins.stretch
        let read = interior.split(inside: origins)
        let before = PersonalPoint(node: read.split.node, origin: read.split.before)
        let after = PersonalPoint(node: read.split.node, origin: read.split.after)
        let bounds = Self.formulas(
            stretch.picking(key) + Self.notAfter(stretch.start, read.split.node)
                + Self.notAfter(read.split.node, stretch.end)
        ) + [
            PersonalPoint(node: stretch.start, origin: origins.before).isAtMost(before, isStrict: false).formula,
            after.isAtMost(PersonalPoint(node: stretch.end, origin: origins.after), isStrict: false).formula
        ]
        let ordered = read.earlier.map { Self.ordered(read.split, after: $0, inside: stretch) }
        
        return (before: before, after: after, course: .all(bounds + ordered))
    }
    
    /// The personal time of `node` inside the stretch: between those at its start and end, and on one course with each
    /// entry read inside it before (`ordered(_:after:inside:)`).
    private func inside(_ node: Int, _ origins: LivedStretchOrigins, of key: StageKey) -> PersonalPoint {
        let stretch = origins.stretch
        let read = interior.origin(of: node, inside: origins)
        let point = PersonalPoint(node: node, origin: read.origin)
        let ordered = read.earlier.map { earlier in
            Self.ordered((node: node, before: read.origin, after: read.origin), after: earlier, inside: stretch)
        }
        let bounds = Self.formulas(stretch.picking(key) + [
            .difference(from: node, to: stretch.start, most: Bound(0, isStrict: true)),
            .difference(from: stretch.end, to: node, most: Bound(0, isStrict: true))
        ]) + [
            PersonalPoint(node: stretch.start, origin: origins.before).isAtMost(point, isStrict: false).formula,
            point.isAtMost(PersonalPoint(node: stretch.end, origin: origins.after), isStrict: false).formula
        ]
        
        return PersonalPoint(node: node, origin: read.origin, condition: .all(bounds + ordered))
    }
    
    /// Where `entry`, read inside the stretch after `earlier`, lies on one non-decreasing course with it: two points in
    /// world order have their personal times in that order, equal ones in either; a point before a split is at most
    /// the course before it, and one at or after it at least the course from it; of two splits apart, the course from
    /// the earlier is at most that before the later. An earlier point outside the stretch is on no course there.
    private static func ordered(
        _ entry: LivedStretchInterior.Entry,
        after earlier: LivedStretchInterior.Entry,
        inside stretch: LivedStretch
    ) -> TimeFormula {
        let outside = any([notAfter(earlier.node, stretch.start), notAfter(stretch.end, earlier.node)])
        let isPoint = entry.before == entry.after
        let isEarlierPoint = earlier.before == earlier.after
        if isPoint, isEarlierPoint {
            let point = PersonalPoint(node: entry.node, origin: entry.before)
            let other = PersonalPoint(node: earlier.node, origin: earlier.before)
            
            return .any([
                outside,
                .all([
                    .atom(.difference(from: entry.node, to: earlier.node, most: Bound(0, isStrict: true))),
                    other.isAtMost(point, isStrict: false).formula
                ]),
                .all([
                    .atom(.difference(from: earlier.node, to: entry.node, most: Bound(0, isStrict: true))),
                    point.isAtMost(other, isStrict: false).formula
                ]),
                .all([other.isAtMost(point, isStrict: false).formula, point.isAtMost(other, isStrict: false).formula])
            ])
        }
        if isPoint {
            return course(at: entry, split: earlier)
        }
        if isEarlierPoint {
            return .any([outside, course(at: earlier, split: entry)])
        }
        
        func preceding(_ first: LivedStretchInterior.Entry, _ second: LivedStretchInterior.Entry) -> TimeFormula {
            .all([
                .atom(.difference(from: second.node, to: first.node, most: Bound(0, isStrict: true))),
                PersonalPoint(node: first.node, origin: first.after)
                    .isAtMost(PersonalPoint(node: second.node, origin: second.before), isStrict: false).formula
            ])
        }
        
        return .any([
            preceding(entry, earlier),
            preceding(earlier, entry),
            .all(formulas(equal(entry.node, earlier.node)))
        ])
    }
    
    /// Where the point lies before the split with its personal time at most the course before it, or at or after the
    /// split with its personal time at least the course from it.
    private static func course(at point: LivedStretchInterior.Entry, split: LivedStretchInterior.Entry) -> TimeFormula {
        let personal = PersonalPoint(node: point.node, origin: point.before)
        
        return .any([
            .all([
                .atom(.difference(from: split.node, to: point.node, most: Bound(0, isStrict: true))),
                personal.isAtMost(PersonalPoint(node: split.node, origin: split.before), isStrict: false).formula
            ]),
            .all(formulas(notAfter(split.node, point.node)) + [
                PersonalPoint(node: split.node, origin: split.after).isAtMost(personal, isStrict: false).formula
            ])
        ])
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
    
    /// Where `first`'s personal time is at most `second`'s; `nil` is before every point.
    private static func compare(_ first: PersonalPoint?, _ second: PersonalPoint?) -> TimeConstraint {
        guard let first else { return .always }
        guard let second else { return .never }
        
        return first.isAtMost(second, isStrict: false)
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
        of candidates: [String: [StageKey]],
        holders: [String: [String?]]
    ) -> (choices: [String: [[String: StageKey]]], candidates: [String: [StageKey]]) {
        func isShared(_ stop: String, _ other: String) -> Bool {
            let held = holders[stop] ?? []
            
            return holders[other]?.contains { held.contains($0) } == true
        }
        func mayMeet(_ stop: String, _ other: String) -> Bool {
            isShared(stop, other) && candidates[stop]?.contains { candidates[other]?.contains($0) == true } == true
        }
        
        var choices: [String: [[String: StageKey]]] = [:]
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
            
            var ways: [[String: StageKey]] = [[:]]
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
    
    /// For each stop the reading's start is `from`, the stages that stop may belong to, and the branch it is read in;
    /// none for a first stage. No stage where that branch is not known, as for a stop whose event holds in several
    /// branches but not in `branch`. In a course there is at most one.
    private func predecessors(of key: StageKey, in branch: String?) -> [(branch: String?, stages: [StageKey])] {
        (froms[key] ?? []).map { stop in
            guard let read = readBranch(ofStop: stop, from: branch).first else { return (branch: branch, stages: []) }
            
            return (branch: read, stages: stops[stop]?[key.entity] ?? [])
        }
    }
    
    /// A first stage, or a reading whose predecessor is read in another branch.
    private func isRoot(_ key: StageKey, in branch: String?) -> Bool {
        predecessors(of: key, in: branch).first.map { $0.branch != branch } ?? true
    }
    
    /// The root the reading reaches through predecessors read in its own branch; `nil` where they reach more than one,
    /// or none.
    private func root(of key: StageKey, in branch: String?, visited: Set<StageKey>) -> StageKey? {
        guard !isRoot(key, in: branch), let predecessor = predecessors(of: key, in: branch).first else { return key }
        
        var roots: Set<StageKey> = []
        for stage in predecessor.stages where !visited.contains(stage) && stage != key {
            guard let root = root(of: stage, in: branch, visited: visited.union([key])) else { return nil }
            
            roots.insert(root)
        }
        
        return roots.count == 1 ? roots.first : nil
    }
    
    /// Whether a later stage may continue itself through starts, some stage each stop may belong to taken for it.
    private static func mayContinueItself(
        _ laterStages: [StageKey],
        froms: [StageKey: [String]],
        stops: [String: [String: [StageKey]]]
    ) -> Bool {
        // By stage, the later stages that may continue it.
        var successors: [StageKey: Set<StageKey>] = [:]
        for later in laterStages {
            for stop in froms[later] ?? [] {
                for stage in stops[stop]?[later.entity] ?? [] {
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
