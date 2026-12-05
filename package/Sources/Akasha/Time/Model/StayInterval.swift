//
//  StayInterval.swift
//  Akasha
//

/// The instants of a stay or a span in one history: from `from`, or before every instant where it is `nil`, to the
/// ending's node where the ending's atoms hold, or past every instant otherwise.
struct StayInterval {
    // MARK: - Property
    let from: Int?
    let ending: StayEnding?
    
    // MARK: - Initializer
    init(from: Int?, ending: StayEnding?) {
        self.from = from
        self.ending = ending
    }
    
    // MARK: - Public
    /// Where it ends before `other` begins; never where it lasts past every instant or `other` begins before every
    /// instant.
    func precedes(_ other: StayInterval) -> TimeConstraint {
        guard let ending, let start = other.from else { return .never }
        
        let before = TimeAtom.difference(from: start, to: ending.node, most: Bound(0, isStrict: true))
        
        return TimeConstraint(ending.atoms + [before])
    }
    
    /// Where it and `other` share no instant: one ends before the other begins.
    func misses(_ other: StayInterval) -> TimeConstraint {
        precedes(other).or(other.precedes(self))
    }
    
    // MARK: - Private
}
