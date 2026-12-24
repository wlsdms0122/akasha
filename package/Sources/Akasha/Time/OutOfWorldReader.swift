//
//  OutOfWorldReader.swift
//  Akasha
//

/// Which of an entity's stages a reference reads at an instant at which it means the entity out of world time, in the
/// branch of a map: of those ended by then, one that no other of them continues through any number of starts, and where
/// none is ended, one that continues no other. Where more than one is so, each history picks one.
struct OutOfWorldReader {
    // MARK: - Property
    /// The stages the reference may read, as read in the branch.
    let stages: [StageKey]
    private let map: StageMap
    
    /// Whether one stage alone is read at each instant of each history, as the stages follow one another in one line.
    var isSettled: Bool {
        stages.count < 2 || map.isCourse(of: stages[0].entity)
    }
    
    /// The instants by which no stage is ended.
    var unended: InstantSet {
        .all(stops.map(before))
    }
    
    /// The stop nodes of the stages a stop may belong to.
    private var stops: [Int] {
        stages.compactMap { map.frames[$0]?.stop }
    }
    
    // MARK: - Initializer
    init(stages: [StageKey], map: StageMap) {
        self.stages = stages
        self.map = map
    }
    
    // MARK: - Public
    /// Where the reference may read the stage past its stop at `node`: the stage is ended by then, and no other that is
    /// continues it. Never for a stage no stop may belong to.
    func ended(_ key: StageKey, at node: Int) -> TimeFormula {
        guard let stop = map.frames[key]?.stop else { return .never }
        
        let isEnded = TimeFormula.atom(.difference(from: node, to: stop, most: Bound(0)))
        
        return .all([isEnded] + continuing(key).map { other in
            .any([Self.unended(other.stop, at: node), other.condition.negation()])
        })
    }
    
    /// Where the reference may read the stage run back from its start at `node`: no stage is ended by then, and the
    /// stage continues no other.
    func unstarted(_ key: StageKey, at node: Int) -> TimeFormula {
        .all([isFirst(key)] + stops.map { Self.unended($0, at: node) })
    }
    
    /// The instants at which the reference may read the stage, past its stop or run back from its start.
    func read(_ key: StageKey) -> InstantSet {
        let isFirst = isFirst(key)
        let unstarted = InstantSet.all([Self.condition(isFirst, fails: isFirst.negation()), unended])
        guard let stop = map.frames[key]?.stop else { return unstarted }
        
        return .any([unstarted, .all([past(stop)] + continuing(key).map { other in
            .any([before(other.stop), Self.condition(other.condition.negation(), fails: other.condition)])
        })])
    }
    
    /// The instants at which it may not.
    func unread(_ key: StageKey) -> InstantSet {
        let isFirst = isFirst(key)
        let started = InstantSet.any([Self.condition(isFirst.negation(), fails: isFirst)] + stops.map(past))
        guard let stop = map.frames[key]?.stop else { return started }
        
        return .all([started, .any([before(stop)] + continuing(key).map { other in
            .all([past(other.stop), Self.condition(other.condition, fails: other.condition.negation())])
        })])
    }
    
    /// Where the stage continues no other.
    func isFirst(_ key: StageKey) -> TimeFormula {
        .all(stages.filter { $0 != key }.map { map.continuing(key, $0).negation() })
    }
    
    /// The instants at or after the stop, none where no stop is picked for its stage.
    func past(_ stop: Int) -> InstantSet {
        .stretch(TimeStretch(lower: (node: stop, isInclusive: true), upper: nil, condition: map.lying(stop)))
    }
    
    /// The stages that may continue the stage and a stop may belong to, each with its stop and where it does.
    func continuing(_ key: StageKey) -> [(stop: Int, condition: TimeFormula)] {
        stages.filter { $0 != key }.compactMap { other in
            let condition = map.continuing(other, key)
            guard let stop = map.frames[other]?.stop, !condition.isNever else { return nil }
            
            return (stop: stop, condition: condition)
        }
    }
    
    // MARK: - Private
    /// The instants before the stop, every one where no stop is picked for its stage.
    private func before(_ stop: Int) -> InstantSet {
        .stretch(TimeStretch(lower: nil, upper: (node: stop, isInclusive: false), condition: .always))
    }
    
    private static func unended(_ stop: Int, at node: Int) -> TimeFormula {
        .atom(.difference(from: stop, to: node, most: Bound(0, isStrict: true)))
    }
    
    private static func condition(_ holds: TimeFormula, fails: TimeFormula) -> InstantSet {
        .condition(holds: TimeConstraint(formula: holds), fails: TimeConstraint(formula: fails))
    }
}
