//
//  ContainmentReader.swift
//  Akasha
//

/// Reads whether a place contains another at one instant in one history (AKASHA-4, Event fields read here): a place
/// contains itself, and another where `located` of that one at it is `true` there. The climb up `within` decides alone
/// until it meets a mover; past one it reads the mover's `located` (`WhereaboutsReader`), whose stays' places climb in
/// turn. Each polarity is written on its own: `holding` where it contains, `failing` where it does not.
///
/// A climb that comes back to a mover it passed reads a cycle, which no history has (`WhereaboutsReader.cycles(at:)`):
/// it holds nowhere and fails everywhere there.
///
/// A position is a place number (`ChoiceTable`), and the places a place contains at the instant are no longer one run
/// of numbers: they are pieces (`PlacePiece`), each in it always, never, or where it contains the piece's mover.
struct ContainmentReader {
    // MARK: - Property
    /// The instant read.
    let node: Int
    private let whereabouts: WhereaboutsReader
    private let containment: PlaceContainment
    /// By stage of a free mover, the node of its position at the instant; `nil` where none is read there.
    private let positions: [StageKey: Int]?
    /// The movers the climb has passed.
    private let visited: Set<String>
    
    // MARK: - Initializer
    init(
        node: Int,
        whereabouts: WhereaboutsReader,
        containment: PlaceContainment,
        positions: [StageKey: Int]?,
        visited: Set<String> = []
    ) {
        self.node = node
        self.whereabouts = whereabouts
        self.containment = containment
        self.positions = positions
        self.visited = visited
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
    
    /// The node of the position of a free mover's stage at the instant; `nil` where none is read there.
    func position(of key: StageKey) -> Int? {
        positions?[key]
    }
    
    /// Where the position `position` names is a place `place` contains at the instant, or, negated, where it is not
    /// one. The places `excluded` contains in its tree are out: no history puts a place inside itself.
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
            guard !condition.alternatives.isEmpty else { continue }
            
            let within = ChoiceTable.position(position, in: piece.run, isNegated: false)
            result = result.or(within.and(condition, limit: whereabouts.limit), limit: whereabouts.limit)
        }
        if isNegated {
            // Somewhere no record names.
            let named = 1...max(containment.places.count, 1)
            result = result.or(ChoiceTable.position(position, in: named, isNegated: true), limit: whereabouts.limit)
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
    
    /// Where `located` of the mover at `place` holds at the instant, or fails, read one mover further up.
    private func moving(_ mover: String, in place: String, isNegated: Bool) -> TimeConstraint {
        guard !visited.contains(mover) else { return isNegated ? .always : .never }
        
        let further = ContainmentReader(
            node: node,
            whereabouts: whereabouts,
            containment: containment,
            positions: positions,
            visited: visited.union([mover])
        )
        
        return whereabouts.placing(mover, in: place, within: further, isNegated: isNegated)
    }
}
