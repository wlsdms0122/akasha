//
//  ContainmentReader.swift
//  Akasha
//

/// Reads whether a place contains another at one instant in one history. The climb up `within` decides alone until it
/// meets a mover; past one it reads a truth node (`TruthDefinitions`) for the mover's `located` holding, or failing,
/// named by place, mover, polarity and instant, so a reading that comes back to a mover reads the node being defined.
/// A node only implies what it stands for, so each polarity has a node of its own.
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
    
    /// Holds in the definitions where the position `position` of the stage lies at the instant: `allowed`, and, for a
    /// place a `location` effect moves, in no place other than itself that it contains there, by the ranks of the
    /// places then (`WhereaboutsReader.ranking(at:)`).
    func place(_ position: Int, of key: StageKey, allowed: TimeConstraint) {
        definitions.hold([allowed], named: ["position", String(position)])
        guard containment.free.contains(key.entity) else { return }
        
        definitions.hold(whereabouts.ranking(at: node), named: ["ranks", String(node)])
        definitions.hold(whereabouts.ranked(position, of: key, at: node), named: ["ranked", String(position)])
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
    
    /// Where the position `position` names is a place `place` contains at the instant, or, negated, where it is not
    /// one. The places `excluded` contains with no mover between are out: no history puts a place inside itself, and
    /// one a mover on the way puts there is ruled out by the ranks (`WhereaboutsReader.ranked(_:of:at:)`).
    func position(_ position: Int, in place: String, excluding excluded: String?, isNegated: Bool) -> TimeConstraint {
        guard !containment.movers.isEmpty else {
            guard let run = containment.run(of: place) else { return .unknown }
            
            return ChoiceTable.position(position, in: run, isNegated: isNegated)
        }
        
        var result = TimeConstraint.never
        for piece in containment.pieces(of: place, excluding: excluded) {
            var condition = piece.isInside != isNegated ? TimeConstraint.always : .never
            if let mover = piece.mover {
                condition = moving(mover, in: place, isNegated: isNegated)
            }
            guard !condition.isNever else { continue }
            
            let within = ChoiceTable.position(position, in: piece.run, isNegated: false)
            result = result.or(within.and(condition))
        }
        if isNegated {
            // Somewhere no record names.
            let named = 1...max(containment.places.count, 1)
            result = result.or(ChoiceTable.position(position, in: named, isNegated: true))
        }
        
        return result
    }
    
    // MARK: - Private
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
    
    /// Where `located` of the mover at `place` holds at the instant, or fails: a node for each polarity, standing for
    /// the mover's reading one mover further up.
    private func moving(_ mover: String, in place: String, isNegated: Bool) -> TimeConstraint {
        guard mover != leaver else { return isNegated ? .always : .never }
        
        let polarity = (isLinked ? "linked " : "") + (isNegated ? "failing" : "holding")
        
        return definitions.truth(named: [place, mover, polarity, String(node), leaver ?? ""]) {
            whereabouts.placing(mover, in: place, within: self, isNegated: isNegated)
        }
    }
}
