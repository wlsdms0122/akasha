//
//  ContainmentReader.swift
//  Akasha
//

/// Reads whether a place contains another at one instant in one history. The climb up `within` decides alone until it
/// meets a mover; past one it reads a truth node (`TruthDefinitions`) for the mover's `located` holding, or failing,
/// named by place, mover, polarity, instant and basis. A node only implies what it stands for, so each polarity has a
/// node of its own, and one for `located` holding is grounded. A loose place is read in place, but where a position
/// leads into one it is read only where it is asked for (`DeferredReadings`).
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
    /// What says that a place contains another.
    let basis: ContainmentBasis
    
    /// Whether it reads positions: by the stays alone it reads none.
    var readsPositions: Bool {
        guard case .stayed = basis else { return true }
        
        return false
    }
    
    // MARK: - Initializer
    init(
        node: Int,
        whereabouts: WhereaboutsReader,
        containment: PlaceContainment,
        anchor: TimePoint?,
        definitions: TruthDefinitions,
        basis: ContainmentBasis = .located
    ) {
        self.node = node
        self.whereabouts = whereabouts
        self.containment = containment
        self.anchor = anchor
        self.definitions = definitions
        self.basis = basis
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
        definitions.hold(stays.constraints, named: ["ranks", String(node)])
        for mover in stays.ranked.sorted() {
            definitions.hold(whereabouts.rank(of: mover, at: node), named: ["rank", mover, String(node)])
        }
        for (outer, run) in containment.outerRuns(for: key.entity) {
            let name = ["ranked", String(position), String(run.lowerBound)]
            let ranked = { [whereabouts, node] in
                whereabouts.ranked(position, in: run, below: outer, of: key, at: node)
            }
            switch containment.onward(from: outer) {
            case let .loose(loose):
                whereabouts.deferred.hold(
                    in: loose,
                    named: name,
                    by: key.entity,
                    at: node,
                    branch: whereabouts.branch,
                    into: definitions,
                    ranked
                )
                
            case .mover:
                definitions.hold(ranked(), named: name)
                
            case .none:
                break
            }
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
            definitions: definitions,
            basis: basis
        )
    }
    
    /// A reader at the same instant that defines its truth nodes in `definitions`.
    func reading(into definitions: TruthDefinitions) -> ContainmentReader {
        ContainmentReader(
            node: node,
            whereabouts: whereabouts,
            containment: containment,
            anchor: anchor,
            definitions: definitions,
            basis: basis
        )
    }
    
    /// A reader at the same instant by `basis`, sharing its truth nodes.
    func reading(by basis: ContainmentBasis) -> ContainmentReader {
        ContainmentReader(
            node: node,
            whereabouts: whereabouts,
            containment: containment,
            anchor: anchor,
            definitions: definitions,
            basis: basis
        )
    }
    
    /// Where the position `position` of `entity` names a place `place` contains at the instant, or, negated, where it
    /// names none. The places `excluded` contains with no mover between are out: no history puts a place inside itself,
    /// and one a mover on the way puts there is ruled out by the ranks (`WhereaboutsReader.ranked(_:in:below:of:at:)`).
    func position(
        _ position: Int,
        of entity: String,
        in place: String,
        excluding excluded: String?,
        isNegated: Bool
    ) -> TimeConstraint {
        guard !containment.movers.isEmpty else {
            guard let run = containment.run(of: place) else { return .unknown }
            
            return ChoiceTable.position(position, in: run, isNegated: isNegated)
        }
        
        whereabouts.ask(place, of: entity, within: self, isNegated: isNegated)
        var runs: [(run: ClosedRange<Int>, condition: TimeConstraint)] = []
        for piece in containment.pieces(of: place, excluding: excluded) {
            var condition = piece.isInside != isNegated ? TimeConstraint.always : .never
            if let mover = piece.mover {
                condition = entering(mover, by: entity, in: place, isNegated: isNegated)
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
    /// Where a position of `entity` in what `mover` contains is in `place` at the instant, or is not, as
    /// `moving(_:in:isNegated:)`, but past the mortal places on the way a loose one is read only where it is asked for
    /// (`DeferredReadings`).
    private func entering(
        _ mover: String,
        by entity: String,
        in place: String,
        isNegated: Bool
    ) -> TimeConstraint {
        if containment.loose.contains(mover) {
            return whereabouts.deferred.truth(
                in: mover,
                named: [place, mover, String(node), basis.name],
                by: entity,
                at: node,
                isNegated: isNegated,
                isGrounded: isGrounded(isNegated: isNegated),
                branch: whereabouts.branch,
                into: definitions
            ) { [self] definitions in
                reading(into: definitions).moving(mover, in: place, isNegated: isNegated)
            }
        }
        guard containment.mortal.contains(mover), let parent = containment.parent(of: mover) else {
            return moving(mover, in: place, isNegated: isNegated)
        }
        guard case let .mover(next) = containment.climb(from: parent, to: place) else {
            return whileExisting(mover, containing(place, parent, isNegated: isNegated), isNegated: isNegated)
        }
        
        return whileExisting(
            mover,
            entering(next, by: entity, in: place, isNegated: isNegated),
            isNegated: isNegated
        )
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
        if case let .stayed(leaver) = basis, mover == leaver {
            return isNegated ? .always : .never
        }
        guard !containment.loose.contains(mover) else {
            return whereabouts.placing(loose: mover, in: place, within: self, isNegated: isNegated)
        }
        if containment.mortal.contains(mover), let parent = containment.parent(of: mover) {
            return whileExisting(mover, containing(place, parent, isNegated: isNegated), isNegated: isNegated)
        }
        
        let polarity = isNegated ? "failing" : "holding"
        
        return definitions.truth(
            named: [place, mover, polarity, String(node), basis.name],
            isGrounded: isGrounded(isNegated: isNegated)
        ) {
            whereabouts.placing(mover, in: place, within: self, isNegated: isNegated)
        }
    }
    
    /// Whether the truth nodes read are grounded (`TruthDefinitions`): those for `located` holding, as a trip may read
    /// at its other end what rests on it. The links alone form no ring.
    private func isGrounded(isNegated: Bool) -> Bool {
        basis == .located && !isNegated
    }
    
    /// Where a place contains the mortal place `mover` at the instant, or, negated, where it does not, `above` being
    /// where it contains the one `mover` is `within`, or does not: `mover` is in that one while it exists and in none
    /// outside that time, so no trip and no other stay of it says more.
    private func whileExisting(_ mover: String, _ above: TimeConstraint, isNegated: Bool) -> TimeConstraint {
        let exists = whereabouts.existing(mover, at: node)
        
        return isNegated ? exists.negation().or(above) : exists.and(above)
    }
}
