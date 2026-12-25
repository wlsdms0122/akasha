//
//  ContainmentReader.swift
//  Akasha
//

/// Reads whether a place contains another at one instant in one history. The climb up `within` decides alone until it
/// meets a mover; past one it reads a truth node (`TruthDefinitions`) for the mover's `located` holding, or failing,
/// named by place, mover, polarity and instant, so a reading that comes back to a mover reads the node being defined.
/// A node only implies what it stands for, so each polarity has a node of its own. A loose place is read in place
/// (`WhereaboutsReader.placing(loose:in:within:isNegated:)`), so one no history needs asks nothing of it.
struct ContainmentReader {
    // MARK: - Property
    /// The instant read.
    let node: Int
    private let whereabouts: WhereaboutsReader
    private let containment: PlaceContainment
    /// The truth nodes the reading defines, and their definitions.
    let definitions: TruthDefinitions
    /// The anchor whose point is the instant, where the reading reads at one.
    private let anchor: TimePoint?
    /// Where given, it reads the links alone, and the place it names and those in it are in none.
    private let leaver: String?
    
    /// Whether it reads by the links alone: each place in the place its `within` or a stay that holds the instant puts
    /// it in, and in none its position alone does.
    var isLinked: Bool {
        leaver != nil
    }
    
    // MARK: - Initializer
    init(
        node: Int,
        whereabouts: WhereaboutsReader,
        containment: PlaceContainment,
        anchor: TimePoint?,
        definitions: TruthDefinitions,
        leaver: String? = nil
    ) {
        self.node = node
        self.whereabouts = whereabouts
        self.containment = containment
        self.anchor = anchor
        self.definitions = definitions
        self.leaver = leaver
    }
    
    // MARK: - Public
    /// Whether `place` contains `other` in every history, or in none; `nil` where the climb meets a mover.
    func fixed(_ place: String, _ other: String) -> Bool? {
        switch containment.climb(from: other, to: place) {
        case .reached:
            return true
            
        case .missed:
            return false
            
        case .mover:
            return nil
        }
    }
    
    /// Where `place` contains `other` at the instant.
    func holding(_ place: String, _ other: String) -> TimeConstraint {
        containing(place, other, isNegated: false)
    }
    
    /// Where `place` does not contain `other` at the instant.
    func failing(_ place: String, _ other: String) -> TimeConstraint {
        containing(place, other, isNegated: true)
    }
    
    /// The node of the position of the stage at the instant, and where it agrees with the stage's other positions and
    /// meets the rules that bind them (`PositionBook`), its place and the definitions the rules read held in the
    /// definitions, whether or not the stage holds the instant; `nil` for a place whose position decides nothing.
    func position(of key: StageKey) -> (node: Int, agreement: TimeConstraint)? {
        guard let read = whereabouts.position(of: key, at: node, anchor: anchor) else { return nil }
        
        place(read.position, of: key, allowed: read.allowed)
        definitions.hold(read.agreement.definitions, named: ["met", String(read.position)])
        
        return (node: read.position, agreement: read.agreement.constraint)
    }
    
    /// The node of the position of the stage of a loose place at the instant, and what binds it, to hold where it is
    /// read alone: where it agrees with the stage's other positions, meets the rules that bind them, and lies at a
    /// place that exists; `nil` for a place whose position decides nothing.
    func position(loose key: StageKey) -> (node: Int, condition: TimeConstraint)? {
        guard let read = whereabouts.position(of: key, at: node, anchor: anchor) else { return nil }
        
        place(read.position, of: key, allowed: .always)
        definitions.hold(read.agreement.definitions, named: ["met", String(read.position)])
        
        return (node: read.position, condition: read.agreement.constraint.and(read.allowed))
    }
    
    /// Holds in the definitions where the position `position` of the stage lies at the instant: `allowed`, and, for a
    /// place a `location` effect moves, in no place other than itself that it contains there, by the ranks of the
    /// places then (`WhereaboutsReader.ranking(at:)`).
    func place(_ position: Int, of key: StageKey, allowed: TimeConstraint) {
        definitions.hold([allowed], named: ["position", String(position)])
        guard containment.free.contains(key.entity) else { return }
        
        let stays = whereabouts.ranking(at: node)
        let ranked = whereabouts.ranked(position, of: key, at: node)
        definitions.hold(stays.constraints, named: ["ranks", String(node)])
        definitions.hold(ranked.constraints, named: ["ranked", String(position)])
        for mover in stays.ranked.union(ranked.ranked).sorted() {
            definitions.hold(whereabouts.rank(of: mover, at: node), named: ["rank", mover, String(node)])
        }
    }
    
    /// A reader of the same reading at the instant `other`, sharing its truth nodes; this one at its own instant.
    func reading(at other: Int) -> ContainmentReader {
        guard other != node else { return self }
        
        return ContainmentReader(
            node: other,
            whereabouts: whereabouts,
            containment: containment,
            anchor: nil,
            definitions: definitions
        )
    }
    
    /// A reader of the links at the same instant, by which `leaver` and what is in it, going along, are in no place.
    func linking(without leaver: String) -> ContainmentReader {
        ContainmentReader(
            node: node,
            whereabouts: whereabouts,
            containment: containment,
            anchor: anchor,
            definitions: definitions,
            leaver: leaver
        )
    }
    
    /// Where `place` contains `other` at the instant, or, negated, where it does not, past the loose and the mortal
    /// places by `within` alone, reading no position of a loose one: `.unknown` where that alone decides it, and never
    /// where the climb meets `subject`, which `other` is in.
    func linked(_ place: String, _ other: String, isNegated: Bool, without subject: String) -> TimeConstraint {
        switch containment.climb(from: other, to: place) {
        case .reached:
            return isNegated ? .never : .always
            
        case .missed:
            return isNegated ? .always : .never
            
        case .mover(subject):
            return .never
            
        case let .mover(mover):
            guard containment.isWithinParent(mover), let parent = containment.parent(of: mover) else {
                return moving(mover, in: place, isNegated: isNegated)
            }
            
            let above = linked(place, parent, isNegated: isNegated, without: subject)
            guard containment.loose.contains(mover) else {
                return whileExisting(mover, above, isNegated: isNegated)
            }
            
            let exists = whereabouts.existing(parent, at: node)
            let held = exists.and(above)
            // A place that does not exist contains nothing, nor does one what it is in.
            var unheld: TimeConstraint = isNegated ? .always : .never
            if place != parent {
                unheld = isNegated ? .unknown : TimeConstraint.unknown.and(whereabouts.existing(place, at: node))
                    .and(outside(subject, place))
            }
            
            return held.or(exists.negation().and(unheld))
        }
    }
    
    /// Where the position `position` names is a place `place` contains at the instant, or, negated, where it is not
    /// one. The places `excluded` contains with no mover between are out: no history puts a place inside itself, and
    /// one a mover on the way puts there is ruled out by the ranks (`WhereaboutsReader.ranked(_:of:at:)`). The position
    /// of a loose place reads no other loose place's (`linked(_:_:isNegated:without:)`).
    func position(_ position: Int, in place: String, excluding excluded: String?, isNegated: Bool) -> TimeConstraint {
        guard !containment.movers.isEmpty else {
            guard let run = containment.run(of: place) else { return .unknown }
            
            return ChoiceTable.position(position, in: run, isNegated: isNegated)
        }
        
        let loose = excluded.flatMap { containment.loose.contains($0) ? $0 : nil }
        let places = containment.places
        var runs: [(run: ClosedRange<Int>, condition: TimeConstraint)] = []
        for piece in containment.pieces(of: place, excluding: excluded) {
            var condition = piece.isInside != isNegated ? TimeConstraint.always : .never
            if let mover = piece.mover {
                condition = loose.map { linked(place, mover, isNegated: isNegated, without: $0) }
                    ?? moving(mover, in: place, isNegated: isNegated)
            }
            if let loose, !condition.isNever {
                condition = condition.and(unringed(loose, from: places[piece.run.lowerBound - 1]))
            }
            if let last = runs.last, last.run.upperBound == piece.run.lowerBound - 1, last.condition == condition {
                runs[runs.count - 1].run = last.run.lowerBound...piece.run.upperBound
            } else {
                runs.append((run: piece.run, condition: condition))
            }
        }
        var result = TimeConstraint.never
        for (run, condition) in runs where !condition.isNever {
            result = result.or(ChoiceTable.position(position, in: run, isNegated: false).and(condition))
        }
        if isNegated {
            // Somewhere no record names.
            let named = 1...max(containment.places.count, 1)
            result = result.or(ChoiceTable.position(position, in: named, isNegated: true))
        }
        
        return result
    }
    
    // MARK: - Private
    /// Where the loose place `subject` does not contain `other` at the instant by `within` alone, past the loose and
    /// the mortal places: one of them, or the place it is in, does not exist, or the way up does not lead to
    /// `subject`. A ring through any other mover is ruled out by the ranks (`WhereaboutsReader.ranked(_:of:at:)`).
    private func unringed(_ subject: String, from other: String) -> TimeConstraint {
        switch containment.climb(from: other, to: subject) {
        case .reached:
            return .never
            
        case .missed:
            return .always
            
        case let .mover(mover):
            guard containment.isWithinParent(mover), let parent = containment.parent(of: mover) else { return .always }
            
            let unringed = unringed(subject, from: parent)
            guard !unringed.isAlways else { return .always }
            
            // The place a mortal one is in always exists; of a loose one that is what may fail.
            let needed = containment.mortal.contains(mover) ? mover : parent
            
            return whereabouts.existing(needed, at: node).negation().or(unringed)
        }
    }
    
    /// Where the loose place `subject` does not contain `place`, as `unringed(_:from:)`, or, where the climb meets a
    /// mover that is neither loose nor mortal, where that one does not lie in it.
    private func outside(_ subject: String, _ place: String) -> TimeConstraint {
        guard
            case let .mover(mover) = containment.climb(from: place, to: subject),
            !containment.isWithinParent(mover)
        else {
            return unringed(subject, from: place)
        }
        
        return moving(mover, in: subject, isNegated: true)
    }
    
    private func containing(_ place: String, _ other: String, isNegated: Bool) -> TimeConstraint {
        switch containment.climb(from: other, to: place) {
        case .reached:
            return isNegated ? .never : .always
            
        case .missed:
            return isNegated ? .always : .never
            
        case let .mover(mover):
            return moving(mover, in: place, isNegated: isNegated)
        }
    }
    
    /// Where `located` of the mover at `place` holds at the instant, or fails: for one that is neither loose nor mortal
    /// a node for each polarity, standing for its reading one mover further up.
    private func moving(_ mover: String, in place: String, isNegated: Bool) -> TimeConstraint {
        guard mover != leaver else { return isNegated ? .always : .never }
        guard !containment.loose.contains(mover) else {
            return whereabouts.placing(loose: mover, in: place, within: self, isNegated: isNegated)
        }
        if containment.mortal.contains(mover), let parent = containment.parent(of: mover) {
            return whileExisting(mover, containing(place, parent, isNegated: isNegated), isNegated: isNegated)
        }
        
        let polarity = (isLinked ? "linked " : "") + (isNegated ? "failing" : "holding")
        
        return definitions.truth(named: [place, mover, polarity, String(node), leaver ?? ""]) {
            whereabouts.placing(mover, in: place, within: self, isNegated: isNegated)
        }
    }
    
    /// Where a place contains the mortal place `mover` at the instant, or, negated, where it does not, `above` being
    /// where it contains the one `mover` is `within`, or does not: `mover` is in that one while it exists and in none
    /// outside that time, so no trip and no other stay of it says more.
    private func whileExisting(_ mover: String, _ above: TimeConstraint, isNegated: Bool) -> TimeConstraint {
        let exists = whereabouts.existing(mover, at: node)
        
        return isNegated ? exists.negation().or(above) : exists.and(above)
    }
}
