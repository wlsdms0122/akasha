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
    /// The instant the reading reads at and, by stage of a free mover, the node of its position there; `nil` where it
    /// reads none.
    private let own: (node: Int, positions: [StageKey: Int])?
    /// The positions readings read at other instants, which a reader at such an instant reads.
    private let book: PositionBook?
    /// Whether the positions at the instant are read from the book.
    private let isBooked: Bool
    
    // MARK: - Initializer
    init(
        node: Int,
        whereabouts: WhereaboutsReader,
        containment: PlaceContainment,
        own: (node: Int, positions: [StageKey: Int])?,
        definitions: TruthDefinitions,
        book: PositionBook? = nil,
        isBooked: Bool = false
    ) {
        self.node = node
        self.whereabouts = whereabouts
        self.containment = containment
        self.own = own
        self.definitions = definitions
        self.book = book
        self.isBooked = isBooked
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
    
    /// The node of the position of a free mover's stage at the instant, and where it agrees with the stage's other
    /// positions (`PositionBook`); `nil` where none is read there.
    func position(of key: StageKey) -> (node: Int, agreement: TimeConstraint)? {
        guard isBooked else {
            guard let own, own.node == node else { return nil }
            
            return own.positions[key].map { (node: $0, agreement: .always) }
        }
        
        return book?.position(of: key, at: node, own: own)
    }
    
    /// A reader of the same reading at the instant `other`, sharing its truth nodes, which reads the positions there
    /// from the book; this one at its own instant. Without a book it reads no position at `other`.
    func reading(at other: Int) -> ContainmentReader {
        guard other != node else { return self }
        
        return ContainmentReader(
            node: other,
            whereabouts: whereabouts,
            containment: containment,
            own: own,
            definitions: definitions,
            book: book,
            isBooked: book != nil
        )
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
        definitions.truth(named: [place, mover, isNegated ? "failing" : "holding", String(node)]) {
            whereabouts.placing(mover, in: place, within: self, isNegated: isNegated)
        }
    }
}
