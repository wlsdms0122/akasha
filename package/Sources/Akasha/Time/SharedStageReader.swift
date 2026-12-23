//
//  SharedStageReader.swift
//  Akasha
//

/// Reads where a history can mean one stage of each entity at each instant so that every proposition a rule holds
/// failing over a window (`WindowRule`) fails. At the instants it reads a pick at, each pick meets the rules
/// (`StagePickTable`). At any other it may pick freely, so it can where no instant has every choice of the stages ruled
/// out: a choice is where a stage it picks does not hold the instant, or one of the propositions holds in it.
struct SharedStageReader {
    // MARK: - Property
    private let map: StageMap
    private let reader: TimeFormReader
    
    // MARK: - Initializer
    init(map: StageMap, reader: TimeFormReader) {
        self.map = map
        self.reader = reader
    }
    
    // MARK: - Public
    /// The constraints that `rule` binds: its node is true, each pick read so far meets it, and no instant of its
    /// window has every choice of the stages ruled out by it and the rules before it related to it. A rule before it is
    /// not read together with it where both windows are unions, or the choices pass the `stage_choices` limit, which is
    /// then recorded (`apart(_:from:reading:)`).
    func constraints(binding rule: WindowRule) -> [DefinitionalForm] {
        let made = map.binding(rule)
        let related = Self.related(to: rule, among: made.earlier)
        var forms = [DefinitionalForm(ChoiceTable.truth(of: rule.truth, isNegated: false))] + made.met
        guard let choices = choices(of: related.entities) else {
            return forms + [DefinitionalForm(.unknown)]
        }
        
        let joined = [rule] + related.rules.filter { $0.moment == rule.moment || $0.window.unions == nil }
        forms += missing(choices, by: joined, over: rule)
        for earlier in joined.dropFirst() where !earlier.unplaced.isEmpty {
            guard rule.moment == earlier.moment || rule.window.unions == nil else {
                forms.append(apart(earlier, from: rule, reading: related.entities))
                continue
            }
            
            forms += unplaced(choices, by: joined, over: earlier).map { earlier.unbound.or($0) }
        }
        for earlier in related.rules where !joined.contains(where: { $0.truth == earlier.truth }) {
            guard rule.window.unions == nil else {
                forms.append(apart(earlier, from: rule, reading: related.entities))
                continue
            }
            
            forms += missing(choices, by: joined + [earlier], over: earlier).map { earlier.unbound.or($0) }
        }
        
        return forms
    }
    
    // MARK: - Private
    /// The rules that read an entity `rule` reads, or one a rule so related does, and every entity they and it read, in
    /// ascending code point order.
    private static func related(
        to rule: WindowRule,
        among rules: [WindowRule]
    ) -> (rules: [WindowRule], entities: [String]) {
        var related: [WindowRule] = []
        var rest = rules
        var entities = rule.entities
        while let index = rest.firstIndex(where: { !$0.entities.isDisjoint(with: entities) }) {
            let next = rest.remove(at: index)
            related.append(next)
            entities.formUnion(next.entities)
        }
        
        return (rules: related, entities: entities.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) })
    }
    
    /// Each choice of a stage, or none, for each of `entities`; `nil` past the `stage_choices` limit.
    private func choices(of entities: [String]) -> [[String: StageKey]]? {
        let stages = entities.map { map.stages(meant: $0, stage: nil, at: nil) }
        let count = stages.reduce(1) { $0.multipliedReportingOverflow(by: $1.count + 1).partialValue }
        guard ResourceLimits.current.allows(count, within: .stageChoices) else { return nil }
        
        return zip(entities, stages).reduce([[:]]) { choices, entry in
            choices.flatMap { choice in
                [choice] + entry.1.map { choice.merging([entry.0: $0]) { $1 } }
            }
        }
    }
    
    /// Where no instant of `base`'s window has each of `choices` ruled out by `rules`.
    private func missing(
        _ choices: [[String: StageKey]],
        by rules: [WindowRule],
        over base: WindowRule
    ) -> [DefinitionalForm] {
        let set = ruledOut(choices, by: rules, over: base, isPlaced: true)
        
        return [base.window.missing(set, reader: reader)] + unplaced(choices, by: rules, over: base)
    }
    
    /// Where, in each stage in which `base`'s proposition holds at instants not known in world time, it fails at every
    /// instant of the window at which each choice of another stage is ruled out.
    private func unplaced(
        _ choices: [[String: StageKey]],
        by rules: [WindowRule],
        over base: WindowRule
    ) -> [DefinitionalForm] {
        base.unplaced.flatMap { key, missed in
            missed(ruledOut(choices.filter { $0[key.entity] != key }, by: rules, over: base, isPlaced: false))
        }
    }
    
    /// The instants at which each of `choices` is ruled out, read among the instants of `base`'s window: a stage it
    /// picks does not hold the instant, one of the entity it picks none of does, or the proposition of one of `rules`
    /// that binds holds there in the stages picked. In a stage where the instants it holds at are not known in world
    /// time, it holds at none where `isPlaced`, as `unplaced(_:by:over:)` reads that stage, and else may.
    private func ruledOut(
        _ choices: [[String: StageKey]],
        by rules: [WindowRule],
        over base: WindowRule,
        isPlaced: Bool
    ) -> InstantSet {
        let entities = Set(rules.flatMap(\.entities)).sorted()
        
        return .all(choices.map { choice in
            let unheld = entities.flatMap { entity -> [InstantSet] in
                guard let key = choice[entity] else {
                    return map.stages(meant: entity, stage: nil, at: nil).compactMap { map.frames[$0] }
                        .map { InstantSet($0) }
                }
                
                return map.frames[key].map(outside) ?? []
            }
            
            return .any(unheld + rules.map { rule in
                let isKnown = isPlaced || !rule.unplaced.contains { choice[$0.key.entity] == $0.key }
                let held = isKnown ? rule.held(choice) : .any([
                    rule.held(choice),
                    .condition(holds: .unknown, fails: .unknown)
                ])
                guard rule.truth != base.truth else { return held }
                
                let bound = InstantSet(whereTrue: rule.truth)
                
                return .all([held, bound] + (rule.moment == base.moment ? [] : [within(rule.window)]))
            })
        })
    }
    
    /// Where `earlier` does not bind, or no instant of `rule`'s window has two stages of one of `entities`, so that no
    /// history chooses; `.unknown` elsewhere.
    private func apart(_ earlier: WindowRule, from rule: WindowRule, reading entities: [String]) -> DefinitionalForm {
        let shared = InstantSet.any(entities.map(overlap))
        
        return earlier.unbound.or(rule.window.missing(shared, reader: reader)).or(DefinitionalForm(.unknown))
    }
    
    /// The instants two stages of the entity hold.
    private func overlap(_ entity: String) -> InstantSet {
        let frames = map.stages(meant: entity, stage: nil, at: nil).compactMap { map.frames[$0] }
        
        return .any(frames.indices.flatMap { index in
            frames[(index + 1)...].map { .all([InstantSet(frames[index]), InstantSet($0)]) }
        })
    }
    
    /// The instants the stage does not hold: those before its start and past its stop.
    private func outside(_ frame: StageFrame) -> [InstantSet] {
        let before = frame.start.map { start in
            TimeStretch(lower: nil, upper: (node: start, isInclusive: false), condition: .always)
        }
        let past = frame.stop.map { stop in
            TimeStretch(lower: (node: stop, isInclusive: false), upper: nil, condition: map.lying(stop))
        }
        
        return [before, past].compactMap { $0.map(InstantSet.stretch) }
    }
    
    /// The instants of a window without unions.
    private func within(_ window: StageWindow) -> InstantSet {
        .all(window.lowers.map { lower in
            .stretch(TimeStretch(lower: lower, upper: nil, condition: .always))
        } + window.uppers.map { upper in
            .stretch(TimeStretch(lower: nil, upper: upper, condition: .always))
        })
    }
}
