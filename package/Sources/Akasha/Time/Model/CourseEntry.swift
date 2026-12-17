//
//  CourseEntry.swift
//  Akasha
//

/// A personal time read on the course of a lived stretch, which bounds the course from below from an instant on and
/// from above up to an instant.
enum CourseEntry: Equatable {
    // MARK: - Property
    /// The personal time at `node`, read from `origin`: the course is at least it from `node` on and at most it up to
    /// `node`.
    case point(node: Int, origin: Int)
    /// A split of the course, which holds no instant of its window from `start` up to `end`: before `start` the course
    /// is at most the personal time at `start` read from `before`, and from `end` on at least that at `end` read from
    /// `after`.
    case split(start: Int, end: Int, before: Int, after: Int)
    
    /// The personal time the course is at least from its node on.
    var lower: PersonalPoint {
        switch self {
        case let .point(node, origin):
            PersonalPoint(node: node, origin: origin)
            
        case let .split(_, end, _, after):
            PersonalPoint(node: end, origin: after)
        }
    }
    /// The personal time the course is at most up to its node, that instant included or not.
    var upper: (value: PersonalPoint, isInclusive: Bool) {
        switch self {
        case let .point(node, origin):
            (value: PersonalPoint(node: node, origin: origin), isInclusive: true)
            
        case let .split(start, _, before, _):
            (value: PersonalPoint(node: start, origin: before), isInclusive: false)
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// Where a non-decreasing course meets this entry's lower bound and `other`'s upper bound: no instant lies under
    /// both, or the lower is at most the upper.
    func isBelow(_ other: CourseEntry) -> TimeFormula {
        let lower = lower
        let upper = other.upper
        
        return .any([
            .atom(.difference(from: lower.node, to: upper.value.node, most: Bound(0, isStrict: upper.isInclusive))),
            lower.isAtMost(upper.value, isStrict: false).formula
        ])
    }
    
    // MARK: - Private
}
