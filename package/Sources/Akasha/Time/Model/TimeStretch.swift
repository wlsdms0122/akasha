//
//  TimeStretch.swift
//  Akasha
//

/// The instants from `lower` to `upper` where `condition` holds, and none where it does not: a bound itself allowed
/// where `isInclusive`, a `nil` side reaching without end.
struct TimeStretch {
    // MARK: - Property
    let lower: (node: Int, isInclusive: Bool)?
    let upper: (node: Int, isInclusive: Bool)?
    let condition: TimeConstraint
    
    // MARK: - Initializer
    init(lower: (node: Int, isInclusive: Bool)?, upper: (node: Int, isInclusive: Bool)?, condition: TimeConstraint) {
        self.lower = lower
        self.upper = upper
        self.condition = condition
    }
    
    /// The instants the stage of `frame` holds.
    init(_ frame: StageFrame) {
        self.init(
            lower: frame.start.map { (node: $0, isInclusive: true) },
            upper: frame.stop.map { (node: $0, isInclusive: true) },
            condition: .always
        )
    }
    
    // MARK: - Public
    /// Where the instant at `edge`, or just past it where not `isInclusive`, lies in it, or, where it is `nil`, where
    /// it reaches back without end.
    func holds(_ edge: InstantSet.Edge?) -> TimeFormula {
        guard let edge else { return lower == nil ? condition.formula : .never }
        
        var atoms: [TimeAtom] = []
        if let lower {
            atoms.append(.difference(
                from: edge.node,
                to: lower.node,
                most: Bound(0, isStrict: edge.isInclusive && !lower.isInclusive)
            ))
        }
        if let upper {
            atoms.append(.difference(
                from: upper.node,
                to: edge.node,
                most: Bound(0, isStrict: !edge.isInclusive || !upper.isInclusive)
            ))
        }
        
        return .all([condition.formula] + atoms.map { .atom($0) })
    }
    
    // MARK: - Private
}
