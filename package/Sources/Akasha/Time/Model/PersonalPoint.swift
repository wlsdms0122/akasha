//
//  PersonalPoint.swift
//  Akasha
//

/// An instant read in a stage: its personal time there is `node` less `origin` (AKASHA-8, Personal time), so two
/// of them compare in the entity's personal order as two distances.
struct PersonalPoint: Equatable {
    // MARK: - Property
    let node: Int
    let origin: Int
    
    // MARK: - Initializer
    init(node: Int, origin: Int) {
        self.node = node
        self.origin = origin
    }
    
    // MARK: - Public
    /// Where this one's personal time is at most `other`'s, or less where `isStrict`.
    func atMost(_ other: PersonalPoint, isStrict: Bool) -> TimeAtom {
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
    
    // MARK: - Private
}
