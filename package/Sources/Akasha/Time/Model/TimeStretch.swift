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
    /// The same instants where `condition` holds as well.
    func restricted(to condition: TimeConstraint) -> TimeStretch {
        TimeStretch(lower: lower, upper: upper, condition: self.condition.and(condition))
    }
    
    // MARK: - Private
}
