//
//  StageMap.swift
//  Akasha
//

/// The stages of the world's entities and the nodes of their readings (AKASHA-8, Stages and personal time; AKASHA-9,
/// Stages across branches), read once from every record's `exists` effects, so the constraints each record makes name
/// the same nodes. A stage is begun by a start of the entity: a first stage by a first start or, where no branch holds
/// one, by none, and each later stage by a start `from` one or more stops. A stage is in each branch its start's event
/// holds in, and a first stage whose start is not recorded is in every branch. A world without branches is one
/// branch, `nil`.
///
/// A reading is a stage read in one branch. Its start is its event's start, one point in every branch, and its stop
/// and origin are nodes of its own. A map reads in `branch`; `reading(in:)` gives the map reading in another.
///
/// A later reading's predecessors are the readings its start continues: the stage of each stop its `from` names, read
/// in the branch of the later reading where the stop's event holds there, and otherwise in the one branch it holds
/// in. A reading's line (AKASHA-9, Personal time across branches) is its predecessors through any number of starts,
/// itself, and the readings of its own branch that have it among theirs.
///
/// Where no start of an entity is `from` more than one stop and no stop of it is continued by two starts that hold in
/// one branch, the readings of a branch form courses that neither split nor merge: those that reach one root there
/// through predecessors in that branch, a first stage or a reading whose predecessor is in another branch, are taken
/// as one course, each on the line of every other. Otherwise the stages may split or merge, and `StageGraph` reads
/// each line. Where a stage may continue itself through starts, whichever stages the stops belong to, each reading
/// has a rank node, and a stop's stage ranks before the readings that continue it, so that no reading is among its
/// own predecessors in any history.
struct StageMap {
    // MARK: - Property
    private(set) var branch: String?
    /// Every branch of the world in ascending code point order, or `nil` alone in a world without branches.
    let branches: [String?]
    /// By branch and then stage, the reading of each stage in the branch.
    private let readings: [String?: [StageKey: StageFrame]]
    /// Each entity's stages: its first stages, then its later ones, each in ascending order of their events' ids.
    private let stagesOfEntity: [String: [StageKey]]
    /// By event, the branches it holds in, in the order of `branches`.
    private let holders: [String: [String?]]
    /// By the stop's event and then its entity, the stages the stop may belong to, one stage in every branch its event
    /// holds in.
    private let stops: [String: [String: [StageKey]]]
    /// By branch, the stop's event and its entity, the node the origin of the stop's reading there is bound to, which
    /// a start continuing the stop reads.
    private let lags: [String?: [String: [String: Int]]]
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
    /// Entities with a lived stretch, whose personal time this stage does not track yet.
    private let stretched: Set<String>
    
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
        var stretched: Set<String> = []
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
            for participant in event.participants ?? [] where participant.lived != nil {
                stretched.insert(participant.entity)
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
        var lags: [String?: [String: [String: Int]]] = [:]
        var stopped: [String?: Set<StageKey>] = [:]
        for entity in entities {
            let line = stagesOfEntity[entity] ?? []
            let stopsOfEntity = named[entity] ?? []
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
                stops[event, default: [:]][entity] = candidates
                for branch in held {
                    lags[branch, default: [:]][event, default: [:]][entity] = table.makeNode()
                    stopped[branch, default: []].formUnion(candidates)
                }
            }
        }
        
        var readings: [String?: [StageKey: StageFrame]] = [:]
        for branch in branches {
            for key in entities.flatMap({ stagesOfEntity[$0] ?? [] }) where isIn(key, branch) {
                let start = key.start.map { table.node(.event($0, .start)) }
                // The personal time of a first stage is 0 at its recorded start (AKASHA-8, Personal time).
                let isFirst = key.start.map { firsts[key.entity]?.contains($0) == true } ?? true
                readings[branch, default: [:]][key] = StageFrame(
                    start: start,
                    stop: stopped[branch]?.contains(key) == true ? table.makeNode() : nil,
                    origin: isFirst ? start ?? table.makeNode() : table.makeNode()
                )
            }
        }
        
        var ranks: [String?: [StageKey: Int]] = [:]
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
        self.lags = lags
        self.starts = starts
        self.froms = froms
        self.continuations = continuations
        self.ranks = ranks
        self.graphs = graphs
        self.stretched = stretched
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
    
    /// The stages a reference to `entity` may mean (AKASHA-8, References to an entity): the one `stage` names; in
    /// `event`, the one its start begins or its stop ends where it holds exactly one start or stop of the entity;
    /// otherwise any, of which the reference means one that holds it. A reference in an event means one stage in every
    /// branch the event holds in (AKASHA-9, What holds in a branch), and a reference read at an instant one in
    /// `branch`.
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
    /// time may read the stage's personal time at its stop (AKASHA-9, Personal time across branches).
    func isContinued(_ key: StageKey) -> Bool {
        froms.contains { later, from in
            later.entity == key.entity
                && frame(of: later, in: branch) != nil
                && from.contains { stop in
                    holders[stop]?.contains(branch) == true && stops[stop]?[key.entity]?.contains(key) == true
                }
        }
    }
    
    /// Where the stop in `event` belongs to the stage `key` in `branch`, its reading there ranks before each reading
    /// that continues the stop as read there; none where the entity's stages cannot continue themselves.
    func ordering(ofStopOf entity: String, at event: String, as key: StageKey, in branch: String?) -> [TimeAtom] {
        guard let rank = ranks[branch]?[key] else { return [] }
        
        var atoms: [TimeAtom] = []
        for later in continuations[event]?[entity] ?? [] {
            for other in branches where readBranch(ofStop: event, from: other) == [branch] {
                guard let laterRank = ranks[other]?[later] else { continue }
                
                atoms.append(.difference(from: laterRank, to: rank, most: Bound(0, isStrict: true)))
            }
        }
        
        return atoms
    }
    
    /// The branch the stop in `event` is read in for a start in `branch`: that branch where the event holds there, and
    /// otherwise the one branch it holds in (AKASHA-9, Stages across branches). None where the event holds in several
    /// branches but not in `branch`, which the reference stage refuses.
    func readBranch(ofStop event: String, from branch: String?) -> [String?] {
        let held = holders[event] ?? []
        if held.contains(branch) {
            return [branch]
        }
        
        return held.count == 1 ? held : []
    }
    
    func tracksPersonalTime(of entity: String) -> Bool {
        !stretched.contains(entity)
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
    
    // MARK: - Private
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
