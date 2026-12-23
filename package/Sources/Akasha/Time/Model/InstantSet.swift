//
//  InstantSet.swift
//  Akasha
//

/// Instants of world time. It is a union of intervals, each from a lower bound of one of its stretches or reaching back
/// without end, so past any instant it begins at that instant or at one of its `lowers`. A condition whose negation the
/// atoms do not state alone, as that a pick names a stage, gives both sides.
indirect enum InstantSet {
    // MARK: - Property
    /// A lower bound: the instant at `node`, or the instants just past it where not `isInclusive`.
    typealias Edge = (node: Int, isInclusive: Bool)
    
    static let every = InstantSet.all([])
    static let none = InstantSet.any([])
    
    case stretch(TimeStretch)
    /// Every instant where `holds` does, and none where `fails` does, one of which every history meets.
    case condition(holds: TimeConstraint, fails: TimeConstraint)
    case all([InstantSet])
    case any([InstantSet])
    /// The set of the one case whose condition holds; none where `absent` holds and no condition does.
    case cases([(condition: TimeFormula, set: InstantSet)], absent: TimeConstraint)
    
    /// The lower bounds of its stretches.
    var lowers: [Edge] {
        switch self {
        case let .stretch(stretch):
            return stretch.lower.map { [$0] } ?? []
            
        case .condition:
            return []
            
        case let .all(sets), let .any(sets):
            return sets.flatMap(\.lowers)
            
        case let .cases(cases, _):
            return cases.flatMap(\.set.lowers)
        }
    }
    
    // MARK: - Initializer
    /// The instants the stage of `frame` holds.
    init(_ frame: StageFrame) {
        self = .stretch(TimeStretch(frame))
    }
    
    /// Every instant where the truth node is true, and none where it is false.
    init(whereTrue node: Int) {
        self = .condition(
            holds: ChoiceTable.truth(of: node, isNegated: false),
            fails: ChoiceTable.truth(of: node, isNegated: true)
        )
    }
    
    // MARK: - Public
    /// Where the instant at `edge`, or just past it where not `isInclusive`, lies in it, or, where it is `nil`, where
    /// it reaches back without end.
    func holds(_ edge: Edge?) -> TimeFormula {
        switch self {
        case let .stretch(stretch):
            return stretch.holds(edge)
            
        case let .condition(holds, _):
            return holds.formula
            
        case let .all(sets):
            return .all(sets.map { $0.holds(edge) })
            
        case let .any(sets):
            return .any(sets.map { $0.holds(edge) })
            
        case let .cases(cases, _):
            return .any(cases.map { .all([$0.condition, $0.set.holds(edge)]) })
        }
    }
    
    /// Where the instant `holds(_:)` reads does not lie in it.
    func misses(_ edge: Edge?) -> TimeFormula {
        switch self {
        case let .stretch(stretch):
            return stretch.holds(edge).negation()
            
        case let .condition(_, fails):
            return fails.formula
            
        case let .all(sets):
            return .any(sets.map { $0.misses(edge) })
            
        case let .any(sets):
            return .all(sets.map { $0.misses(edge) })
            
        case let .cases(cases, absent):
            return .any([absent.formula] + cases.map { .all([$0.condition, $0.set.misses(edge)]) })
        }
    }
    
    // MARK: - Private
}
