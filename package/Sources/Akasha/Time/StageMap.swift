//
//  StageMap.swift
//  Akasha
//

// The stages of the world's entities and the nodes of their readings (AKASHA-8, Stages and personal time; AKASHA-9,
// Stages across branches), read once from every record's `exists` effects, so the constraints each record makes name
// the same nodes. A stage is begun by a start of the entity: a first stage by a first start or, where no branch holds
// one, by none, and each later stage by a start `from` a stop. A stage is in each branch its start's event holds in,
// and a first stage whose start is not recorded is in every branch. A world without branches is one branch, `nil`.
//
// A reading is a stage read in one branch. Its start is its event's start, one point in every branch, and its stop
// and origin are nodes of its own. A map reads in `branch`; `reading(in:)` gives the map reading in another.
struct StageMap {
    // MARK: - Property
    private(set) var branch: String?
    // Every branch of the world in ascending code point order, or `nil` alone in a world without branches.
    let branches: [String?]
    // By branch and then stage, the reading of each stage in the branch.
    private let readings: [String?: [StageKey: StageFrame]]
    // Each entity's stages: its first stages, then its later ones, each in ascending order of their events' ids.
    private let lines: [String: [StageKey]]
    // By event, the branches it holds in, in the order of `branches`.
    private let holders: [String: [String?]]
    // By the stop's event and then its entity, the stages the stop may belong to, one stage in every branch its event
    // holds in.
    private let stops: [String: [String: [StageKey]]]
    // By branch, the stop's event and its entity, the node the origin of the stop's reading there is bound to, which
    // a start continuing the stop reads.
    private let lags: [String?: [String: [String: Int]]]
    // By event and then entity, the stage a start in the event begins.
    private let starts: [String: [String: StageKey]]
    // Entities with a lived stretch, whose personal time this stage does not track yet.
    private let stretched: Set<String>
    
    // The readings in `branch`.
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
                    laters[entity, default: []].append(record.id)
                    starts[record.id, default: [:]][entity] = StageKey(entity: entity, start: record.id)
                    continued[entity, default: [:]][from, default: []].insert(record.id)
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
        
        var lines: [String: [StageKey]] = [:]
        for entity in entities {
            let first = firsts[entity]?.map { StageKey(entity: entity, start: $0) }
            let later = (laters[entity] ?? []).map { StageKey(entity: entity, start: $0) }
            lines[entity] = (first ?? [StageKey(entity: entity, start: nil)]) + later
        }
        
        var stops: [String: [String: [StageKey]]] = [:]
        var lags: [String?: [String: [String: Int]]] = [:]
        var stopped: [String?: Set<StageKey>] = [:]
        for entity in entities {
            let line = lines[entity] ?? []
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
            for key in entities.flatMap({ lines[$0] ?? [] }) where isIn(key, branch) {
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
        
        self.branch = branches[0]
        self.branches = branches
        self.readings = readings
        self.lines = lines
        self.holders = holders
        self.stops = stops
        self.lags = lags
        self.starts = starts
        self.stretched = stretched
    }
    
    // MARK: - Public
    // The same stages, read in `branch`.
    func reading(in branch: String?) -> StageMap {
        var map = self
        map.branch = branch
        
        return map
    }
    
    // The branches the event holds in; none for an id that is not an event's.
    func branches(of event: String) -> [String?] {
        holders[event] ?? []
    }
    
    func frame(of key: StageKey, in branch: String?) -> StageFrame? {
        readings[branch]?[key]
    }
    
    // The stages a reference to `entity` may mean (AKASHA-8, References to an entity): the one `stage` names; in
    // `event`, the one its start begins or its stop ends where it holds exactly one start or stop of the entity;
    // otherwise any, of which the reference means one that holds it. A reference in an event means one stage in every
    // branch the event holds in (AKASHA-9, What holds in a branch), and a reference read at an instant one in `branch`.
    func stages(meant entity: String, stage: String?, at event: String?) -> [StageKey] {
        if let stage {
            return [StageKey(entity: entity, start: stage)]
        }
        guard let event else { return (lines[entity] ?? []).filter { frame(of: $0, in: branch) != nil } }
        
        let start = starts[event]?[entity]
        let stop = stops[event]?[entity]
        if let start, stop == nil {
            return [start]
        }
        if let stop, start == nil {
            return stop
        }
        let held = branches(of: event)
        
        return (lines[entity] ?? []).filter { key in held.allSatisfy { frame(of: key, in: $0) != nil } }
    }
    
    // Whether the event holds exactly one start or stop of the entity, which gives the stage a reference there means.
    func fixesStage(of entity: String, at event: String) -> Bool {
        (starts[event]?[entity] == nil) != (stops[event]?[entity] == nil)
    }
    
    func stopStages(of entity: String, at event: String) -> [StageKey] {
        stops[event]?[entity] ?? []
    }
    
    func lag(ofStopOf entity: String, at event: String, in branch: String?) -> Int? {
        lags[branch]?[event]?[entity]
    }
    
    func tracksPersonalTime(of entity: String) -> Bool {
        !stretched.contains(entity)
    }
    
    // The stage holds `from` to `to` in `branch`: `from` not before its start, `to` not after its stop. A stage not
    // in the branch holds nothing there.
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
}
