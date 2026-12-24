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
    /// window has every choice of the stages ruled out by it and the rules before it related to it: by those whose
    /// windows are no unions wherever they hold the instant, and by those of each set of the other windows at the
    /// instants the set shares. `.unknown` where the choices or the sets pass the `stage_choices` limit, which is then
    /// recorded, and where what a set rules out is not read (`unknown(_:over:reading:pickedOutside:)`).
    func constraints(binding rule: WindowRule) -> [DefinitionalForm] {
        let made = map.binding(rule)
        let related = Self.related(to: rule, among: made.earlier)
        var forms = [DefinitionalForm(ChoiceTable.truth(of: rule.truth, isNegated: false))] + made.met
        let pickedOutside = Set(([rule] + related.rules).filter(\.isPickedOutside).flatMap(\.entities))
        let joined = [rule] + related.rules.filter { $0.moment == rule.moment || $0.window.unions == nil }
        let apart = Self.groups(of: related.rules.filter { $0.moment != rule.moment && $0.window.unions != nil })
        guard
            let choices = choices(of: related.entities, pickedOutside: pickedOutside),
            ResourceLimits.current.allows(1 << min(apart.count, Int.bitWidth - 2), within: .stageChoices)
        else {
            return forms + [DefinitionalForm(.unknown)]
        }
        
        forms.append(missing(choices, by: joined, within: rule.window, of: [rule.moment], binding: rule))
        for read in joined where !read.unplaced.isEmpty {
            forms += read.moment == rule.moment || rule.window.unions == nil
                ? unplaced(choices, by: joined, of: read, binding: rule)
                : [unknown([rule, read], over: rule, reading: related.entities, pickedOutside: pickedOutside)]
        }
        for mask in 1..<(1 << apart.count) {
            let groups = apart.indices.filter { mask & (1 << $0) != 0 }.map { apart[$0] }
            forms += missing(
                choices,
                by: joined,
                and: groups,
                binding: rule,
                reading: related.entities,
                pickedOutside: pickedOutside
            )
        }
        
        return forms
    }
    
    // MARK: - Private
    /// The rules by the moment their windows are of, in the order made.
    private static func groups(of rules: [WindowRule]) -> [[WindowRule]] {
        rules.reduce(into: []) { groups, rule in
            guard let index = groups.firstIndex(where: { $0[0].moment == rule.moment }) else {
                groups.append([rule])
                return
            }
            
            groups[index].append(rule)
        }
    }
    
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
    
    /// Where no instant of `window`, the instants the windows of `moments` share, has each of `choices` ruled out by
    /// `rules`, `rule` the one bound.
    private func missing(
        _ choices: [[String: StageMeaning]],
        by rules: [WindowRule],
        within window: StageWindow,
        of moments: [Moment],
        binding rule: WindowRule
    ) -> DefinitionalForm {
        window.missing(
            ruledOut(choices, by: rules, within: moments, binding: rule, isPlaced: true),
            reader: reader
        )
    }
    
    /// Where, in each stage in which the proposition of `read`, one of `rules`, holds at instants not known in world
    /// time, it fails at every instant of its window at which each choice of another stage is ruled out. Each window of
    /// the others is no union or is its own.
    private func unplaced(
        _ choices: [[String: StageMeaning]],
        by rules: [WindowRule],
        of read: WindowRule,
        binding rule: WindowRule
    ) -> [DefinitionalForm] {
        read.unplaced.flatMap { key, missed in
            let others = choices.filter { $0[key.entity] != .held(key) }
            let set = ruledOut(others, by: rules, within: [read.moment], binding: rule, isPlaced: false)
            
            return missed(set).map { read.truth == rule.truth ? $0 : read.unbound.or($0) }
        }
    }
    
    /// Where no instant the windows of `groups` share, and `rule`'s where it is a union, has each of `choices` ruled
    /// out by `joined` and every rule of `groups`.
    private func missing(
        _ choices: [[String: StageMeaning]],
        by joined: [WindowRule],
        and groups: [[WindowRule]],
        binding rule: WindowRule,
        reading entities: [String],
        pickedOutside: Set<String>
    ) -> [DefinitionalForm] {
        let unions = (rule.window.unions == nil ? [] : [rule]) + groups.map { $0[0] }
        let rules = joined + groups.flatMap { $0 }
        var window: StageWindow? = unions[0].window
        for other in unions.dropFirst() {
            window = window.flatMap { reader.intersection(of: $0, other.window) }
        }
        guard let window else {
            return [unknown(rules, over: unions[0], reading: entities, pickedOutside: pickedOutside)]
        }
        
        let definitions = window.definitions.isEmpty ? [] : [TimeConstraint(window.definitions)]
        var forms = [
            missing(choices, by: rules, within: window, of: unions.map(\.moment), binding: rule),
            DefinitionalForm(.always, definitions: definitions)
        ]
        // What such a stage holds is read over the window of its own rule alone, so with no other union.
        for read in rules where !read.unplaced.isEmpty {
            forms += unions.count == 1 && read.moment == unions[0].moment
                ? unplaced(choices, by: rules, of: read, binding: rule)
                : [unknown(rules, over: unions[0], reading: entities, pickedOutside: pickedOutside)]
        }
        
        return forms
    }
    
    /// The instants at which each of `choices` is ruled out, read among those the windows of `moments` share: a stage
    /// it picks as holding the instant does not, one of an entity it picks none so of does, the stage it picks out of
    /// world time is not read there, or the proposition of one of `rules` that binds holds there in the stages picked.
    /// In a stage where the instants it holds at are not known in world time, it holds at none where `isPlaced`, as
    /// `unplaced(_:by:of:binding:)` reads that stage, and else may.
    private func ruledOut(
        _ choices: [[String: StageMeaning]],
        by rules: [WindowRule],
        within moments: [Moment],
        binding rule: WindowRule,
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
                .any(unread(choices[index], of: entities) + rules.map { read in
                    held(read, in: choices[index], within: moments, binding: rule, isPlaced: isPlaced)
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
    
    /// The instants at which the proposition of `read` holds in the stages picked, where that rule binds, as `rule`
    /// does, read among those the windows of `moments` share, as `ruledOut(_:by:within:binding:isPlaced:)` does.
    private func held(
        _ read: WindowRule,
        in choice: [String: StageMeaning],
        within moments: [Moment],
        binding rule: WindowRule,
        isPlaced: Bool
    ) -> InstantSet {
        let isKnown = isPlaced || !read.unplaced.contains { choice[$0.key.entity] == .held($0.key) }
        let held = isKnown ? read.held(choice) : .any([
            read.held(choice),
            .condition(holds: .unknown, fails: .unknown)
        ])
        let bound = read.truth == rule.truth ? [] : [InstantSet(whereTrue: read.truth)]
        
        return .all([held] + bound + (moments.contains(read.moment) ? [] : [within(read.window)]))
    }
    
    /// Where some of `rules` do not bind, or no instant of the window of `read`, one of them, has two stages a
    /// reference to one of `entities` may mean, so that no history chooses; `.unknown` elsewhere.
    private func unknown(
        _ rules: [WindowRule],
        over read: WindowRule,
        reading entities: [String],
        pickedOutside: Set<String>
    ) -> DefinitionalForm {
        let shared = InstantSet.any(entities.map(overlap) + entities.filter(pickedOutside.contains).map(outsideOverlap))
        
        return rules.reduce(read.window.missing(shared, reader: reader)) { $0.or($1.unbound) }
            .or(DefinitionalForm(.unknown))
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
