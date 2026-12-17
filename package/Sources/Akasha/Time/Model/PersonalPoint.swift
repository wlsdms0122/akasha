//
//  PersonalPoint.swift
//  Akasha
//

/// An instant read in a stage: its personal time there is `node` less `origin`, so two of them compare in the entity's
/// personal order as two distances. It is read so where `condition` holds, as where the instant lies in the part of the
/// stage `origin` is the personal origin of (`StageMap.personal(at:in:)`); the node and origin tell one reading.
struct PersonalPoint: Equatable {
    // MARK: - Property
    let node: Int
    let origin: Int
    let condition: TimeFormula
    
    // MARK: - Initializer
    init(node: Int, origin: Int, condition: TimeFormula = .always) {
        self.node = node
        self.origin = origin
        self.condition = condition
    }
    
    // MARK: - Public
    static func == (lhs: PersonalPoint, rhs: PersonalPoint) -> Bool {
        lhs.node == rhs.node && lhs.origin == rhs.origin
    }
    
    /// Where both are read so and this one's personal time is at most `other`'s, or less where `isStrict`.
    func isAtMost(_ other: PersonalPoint, isStrict: Bool) -> TimeConstraint {
        TimeConstraint(formula: .all([condition, other.condition, .atom(atMost(other, isStrict: isStrict))]))
    }
    
    /// The personal time `node` stands for, read from the same origin under the same condition, as a lapse is the
    /// personal time of its start grown by a length.
    func moved(to node: Int) -> PersonalPoint {
        PersonalPoint(node: node, origin: origin, condition: condition)
    }
    
    // MARK: - Private
    /// Where this one's personal time is at most `other`'s, or less where `isStrict`, wherever each is read.
    private func atMost(_ other: PersonalPoint, isStrict: Bool) -> TimeAtom {
        let bound = Bound(0, isStrict: isStrict)
        guard origin != other.origin else { return .difference(from: other.node, to: node, most: bound) }
        
        return .link(DifferenceLink(
            from: origin,
            to: node,
            baseFrom: other.origin,
            baseTo: other.node,
            range: DistanceRange(least: nil, most: bound)
        ))
    }
}
