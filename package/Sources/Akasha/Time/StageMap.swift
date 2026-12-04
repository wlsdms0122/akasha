//
//  StageMap.swift
//  Akasha
//

// The stages of the world's entities and their nodes (AKASHA-8, Stages and personal time), read once from every
// record's `exists` effects, so the constraints each record makes name the same nodes. A stage is begun by a start of
// the entity: its first stage by a first start or, unrecorded, by none, and each later stage by a start `from` a stop.
struct StageMap {
    // MARK: - Property
    let frames: [StageKey: StageFrame]
    // Each entity's stages, its first stage first, then its later ones in ascending order of their events' ids.
    private let lines: [String: [StageKey]]
    // By the stop's event and then its entity: the stages the stop may belong to, and the node its stage's origin is
    // bound to there, which the start continuing it reads.
    private let stops: [String: [String: [StageKey]]]
    private let lags: [String: [String: Int]]
    // By event and then entity, the stage a start in the event begins.
    private let starts: [String: [String: StageKey]]
    // Entities with a lived stretch, whose personal time this stage does not track yet.
    private let stretched: Set<String>
    
    // MARK: - Initializer
    init(canon: Canon, table: PointTable) {
        var entities: [String] = []
        var firsts: [String: String] = [:]
        var laters: [String: [String]] = [:]
        var starts: [String: [String: StageKey]] = [:]
        var named: [String: [String: String?]] = [:]
        var continued: [String: [String: String]] = [:]
        var stretched: Set<String> = []
        for record in canon.records {
            if case .entity = record.form {
                entities.append(record.id)
            }
            guard case let .event(event) = record.form else { continue }
            
            for effect in event.effects ?? [] {
                guard case let .exists(entity, change) = effect else { continue }
                
                switch change {
                case .firstStart:
                    firsts[entity] = record.id
                    starts[record.id, default: [:]][entity] = StageKey(entity: entity, start: record.id)
                    
                case let .stop(stage):
                    named[entity, default: [:]][record.id] = .some(stage)
                    
                case let .laterStart(from, _):
                    laters[entity, default: []].append(record.id)
                    starts[record.id, default: [:]][entity] = StageKey(entity: entity, start: record.id)
                    continued[entity, default: [:]][from] = record.id
                }
            }
            for participant in event.participants ?? [] where participant.lived != nil {
                stretched.insert(participant.entity)
            }
        }
        var lines: [String: [StageKey]] = [:]
        for entity in entities {
            let first = StageKey(entity: entity, start: firsts[entity])
            lines[entity] = [first] + (laters[entity] ?? []).map { StageKey(entity: entity, start: $0) }
        }
        
        var stops: [String: [String: [StageKey]]] = [:]
        var lags: [String: [String: Int]] = [:]
        var stopped: Set<StageKey> = []
        for (entity, stopsOfEntity) in named {
            let line = lines[entity] ?? []
            let taken = Set(stopsOfEntity.values.compactMap { $0 }.map { StageKey(entity: entity, start: $0) })
            for (event, stage) in stopsOfEntity {
                var candidates = line
                if let stage {
                    candidates = [StageKey(entity: entity, start: stage)]
                } else {
                    // A stage has one stop, and the stage started `from` this stop comes after the one it ends.
                    let successor = continued[entity]?[event]
                    candidates.removeAll { taken.contains($0) || $0.start != nil && $0.start == successor }
                }
                stops[event, default: [:]][entity] = candidates
                lags[event, default: [:]][entity] = table.makeNode()
                stopped.formUnion(candidates)
            }
        }
        
        var frames: [StageKey: StageFrame] = [:]
        for key in lines.values.joined() {
            let start = key.start.map { table.node(.event($0, .start)) }
            // The first stage's personal time is 0 at its recorded start (AKASHA-8, Personal time).
            let isFirst = lines[key.entity]?.first == key
            frames[key] = StageFrame(
                start: start,
                stop: stopped.contains(key) ? table.makeNode() : nil,
                origin: isFirst ? start ?? table.makeNode() : table.makeNode()
            )
        }
        
        self.frames = frames
        self.lines = lines
        self.stops = stops
        self.lags = lags
        self.starts = starts
        self.stretched = stretched
    }
    
    // MARK: - Public
    // The stages a reference to `entity` may mean (AKASHA-8, References to an entity): the one `stage` names; in
    // `event`, the one its start begins or its stop ends where it holds exactly one start or stop of the entity;
    // otherwise any, of which the reference means one that holds it.
    func stages(meant entity: String, stage: String?, at event: String?) -> [StageKey] {
        if let stage {
            return [StageKey(entity: entity, start: stage)]
        }
        if let event {
            let start = starts[event]?[entity]
            let stop = stops[event]?[entity]
            if let start, stop == nil {
                return [start]
            }
            if let stop, start == nil {
                return stop
            }
        }
        
        return lines[entity] ?? []
    }
    
    // Whether the event holds exactly one start or stop of the entity, which gives the stage a reference there means.
    func fixesStage(of entity: String, at event: String) -> Bool {
        (starts[event]?[entity] == nil) != (stops[event]?[entity] == nil)
    }
    
    func stopStages(of entity: String, at event: String) -> [StageKey] {
        stops[event]?[entity] ?? []
    }
    
    func lag(ofStopOf entity: String, at event: String) -> Int? {
        lags[event]?[entity]
    }
    
    func tracksPersonalTime(of entity: String) -> Bool {
        !stretched.contains(entity)
    }
    
    // The stage holds `from` to `to`: `from` not before its start, `to` not after its stop.
    func holding(_ key: StageKey, from: Int, to: Int) -> [TimeAtom] {
        guard let frame = frames[key] else { return [] }
        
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
