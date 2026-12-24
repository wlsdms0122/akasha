//
//  SharedStageReader.swift
//  Akasha
//

/// Reads where a history can mean one stage of each entity at each instant so that every proposition a rule holds
/// failing over a window (`WindowRule`) fails. At the instants it reads a pick at, each pick meets the rules
/// (`StagePickTable`). At any other it may pick freely, so it can where no instant has every choice of the stages ruled
/// out: a choice is where a reference cannot mean what it picks at the instant, or one of the propositions holds in it.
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
        let pickedOutside = Set(([rule] + related.rules).filter(\.isPickedOutside).flatMap(\.entities))
        guard let choices = choices(of: related.entities, pickedOutside: pickedOutside) else {
            return forms + [DefinitionalForm(.unknown)]
        }
        
        let joined = [rule] + related.rules.filter { $0.moment == rule.moment || $0.window.unions == nil }
        forms += missing(choices, by: joined, over: rule)
        for earlier in joined.dropFirst() where !earlier.unplaced.isEmpty {
            guard rule.moment == earlier.moment || rule.window.unions == nil else {
                forms.append(apart(earlier, from: rule, reading: related.entities, pickedOutside: pickedOutside))
                continue
            }
            
            forms += unplaced(choices, by: joined, over: earlier).map { earlier.unbound.or($0) }
        }
        for earlier in related.rules where !joined.contains(where: { $0.truth == earlier.truth }) {
            guard rule.window.unions == nil else {
                forms.append(apart(earlier, from: rule, reading: related.entities, pickedOutside: pickedOutside))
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
    
    /// Each choice of what a reference to each of `entities` means: a stage that holds the instant, or no stage, or,
    /// for one of `pickedOutside`, one read out of world time; `nil` past the `stage_choices` limit.
    private func choices(of entities: [String], pickedOutside: Set<String>) -> [[String: StageMeaning]]? {
        let meanings = entities.map { entity -> [StageMeaning?] in
            let stages = map.stages(meant: entity, stage: nil, at: nil)
            
            return (pickedOutside.contains(entity) ? stages.map(StageMeaning.outOfWorld) : [nil])
                + stages.map(StageMeaning.held)
        }
        let count = meanings.reduce(1) { $0.multipliedReportingOverflow(by: $1.count).partialValue }
        guard ResourceLimits.current.allows(count, within: .stageChoices) else { return nil }
        
        return zip(entities, meanings).reduce([[:]]) { choices, entry in
            choices.flatMap { choice in
                entry.1.map { meaning in meaning.map { choice.merging([entry.0: $0]) { $1 } } ?? choice }
            }
        }
    }
    
    /// Where no instant of `base`'s window has each of `choices` ruled out by `rules`.
    private func missing(
        _ choices: [[String: StageMeaning]],
        by rules: [WindowRule],
        over base: WindowRule
    ) -> [DefinitionalForm] {
        let set = ruledOut(choices, by: rules, over: base, isPlaced: true)
        
        return [base.window.missing(set, reader: reader)] + unplaced(choices, by: rules, over: base)
    }
    
    /// Where, in each stage in which `base`'s proposition holds at instants not known in world time, it fails at every
    /// instant of the window at which each choice of another stage is ruled out.
    private func unplaced(
        _ choices: [[String: StageMeaning]],
        by rules: [WindowRule],
        over base: WindowRule
    ) -> [DefinitionalForm] {
        base.unplaced.flatMap { key, missed in
            missed(ruledOut(choices.filter { $0[key.entity] != .held(key) }, by: rules, over: base, isPlaced: false))
        }
    }
    
    /// The instants at which each of `choices` is ruled out, read among the instants of `base`'s window: a stage it
    /// picks as holding the instant does not, one of an entity it picks none so of does, the stage it picks out of
    /// world time is not read there, or the proposition of one of `rules` that binds holds there in the stages picked.
    /// In a stage where the instants it holds at are not known in world time, it holds at none where `isPlaced`, as
    /// `unplaced(_:by:over:)` reads that stage, and else may.
    private func ruledOut(
        _ choices: [[String: StageMeaning]],
        by rules: [WindowRule],
        over base: WindowRule,
        isPlaced: Bool
    ) -> InstantSet {
        let entities = Set(rules.flatMap(\.entities)).sorted()
        let groups = Dictionary(grouping: choices.indices) { index in
            entities.map { entity -> StageKey? in
                guard case let .held(key)? = choices[index][entity] else { return nil }
                
                return key
            }
        }
        
        return .all(groups.values.sorted { $0[0] < $1[0] }.map { indices in
            let unheld = entities.flatMap { entity -> [InstantSet] in
                guard case let .held(key)? = choices[indices[0]][entity] else {
                    return map.stages(meant: entity, stage: nil, at: nil)
                        .compactMap { map.frames[$0] }
                        .map { InstantSet($0) }
                }
                
                return map.frames[key].map(outside) ?? []
            }
            
            return .any(unheld + [.all(indices.map { index in
                .any(unread(choices[index], of: entities) + rules.map { rule in
                    held(rule, in: choices[index], over: base, isPlaced: isPlaced)
                })
            })])
        })
    }
    
    /// The instants at which the reference to one of `entities` may not read the stage `choice` picks out of world
    /// time.
    private func unread(_ choice: [String: StageMeaning], of entities: [String]) -> [InstantSet] {
        entities.compactMap { entity in
            guard case let .outOfWorld(key)? = choice[entity] else { return nil }
            
            return OutOfWorldReader(stages: map.stages(meant: entity, stage: nil, at: nil), map: map).unread(key)
        }
    }
    
    /// The instants at which the proposition of `rule` holds in the stages picked, where the rule binds, read among the
    /// instants of `base`'s window as `ruledOut(_:by:over:isPlaced:)` reads them.
    private func held(
        _ rule: WindowRule,
        in choice: [String: StageMeaning],
        over base: WindowRule,
        isPlaced: Bool
    ) -> InstantSet {
        let isKnown = isPlaced || !rule.unplaced.contains { choice[$0.key.entity] == .held($0.key) }
        let held = isKnown ? rule.held(choice) : .any([
            rule.held(choice),
            .condition(holds: .unknown, fails: .unknown)
        ])
        guard rule.truth != base.truth else { return held }
        
        let bound = InstantSet(whereTrue: rule.truth)
        
        return .all([held, bound] + (rule.moment == base.moment ? [] : [within(rule.window)]))
    }
    
    /// Where `earlier` does not bind, or no instant of `rule`'s window has two stages a reference to one of `entities`
    /// may mean, so that no history chooses; `.unknown` elsewhere.
    private func apart(
        _ earlier: WindowRule,
        from rule: WindowRule,
        reading entities: [String],
        pickedOutside: Set<String>
    ) -> DefinitionalForm {
        let shared = InstantSet.any(entities.map(overlap) + entities.filter(pickedOutside.contains).map(outsideOverlap))
        
        return earlier.unbound.or(rule.window.missing(shared, reader: reader)).or(DefinitionalForm(.unknown))
    }
    
    /// The instants two stages of the entity hold.
    private func overlap(_ entity: String) -> InstantSet {
        let frames = map.stages(meant: entity, stage: nil, at: nil).compactMap { map.frames[$0] }
        
        return .any(frames.indices.flatMap { index in
            frames[(index + 1)...].map { .all([InstantSet(frames[index]), InstantSet($0)]) }
        })
    }
    
    /// The instants no stage of the entity holds at which two of them may be read out of world time.
    private func outsideOverlap(_ entity: String) -> InstantSet {
        let stages = map.stages(meant: entity, stage: nil, at: nil)
        let read = stages.map(OutOfWorldReader(stages: stages, map: map).read)
        let unheld = stages.compactMap { map.frames[$0] }.map { InstantSet.any(outside($0)) }
        
        return .all(unheld + [.any(read.indices.flatMap { index in
            read[(index + 1)...].map { .all([read[index], $0]) }
        })])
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
