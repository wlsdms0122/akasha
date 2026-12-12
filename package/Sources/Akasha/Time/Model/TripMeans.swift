//
//  TripMeans.swift
//  Akasha
//

/// The means of a trip that arrives at a stay, as the caller of `WhereaboutsReader`'s nearness reads it: the `means` of
/// the `location` effect that gives the later stay, where no other stay of the stage lies between.
enum TripMeans {
    // MARK: - Property
    /// The trip has no means.
    case none
    /// The trip has the means where `has` holds and none where `lacks`, the negation of `has`, holds.
    case given(String, has: TimeConstraint, lacks: TimeConstraint)
    /// The trip has the means or none, which one not read.
    case open(String)
    
    /// The means the trip may have.
    var named: String? {
        switch self {
        case .none:
            return nil
            
        case let .given(means, _, _), let .open(means):
            return means
        }
    }
    
    /// Where the trip has its means and where it has none, `unknown` both where that is not read; `nil` for no means.
    var condition: (has: TimeConstraint, lacks: TimeConstraint)? {
        switch self {
        case .none:
            return nil
            
        case let .given(_, has, lacks):
            return (has: has, lacks: lacks)
            
        case .open:
            return (has: .unknown, lacks: .unknown)
        }
    }
    
    /// Each way the means may stand and where it does: the means or none as each condition holds, both as one choice
    /// where that is not read, and one alone where the condition is decided.
    var ways: [(condition: TimeConstraint, means: [String?])] {
        switch self {
        case .none:
            return [(condition: .always, means: [nil])]
            
        case let .open(means):
            return [(condition: .always, means: [nil, means])]
            
        case let .given(means, has, lacks):
            guard !has.isAlways else { return [(condition: .always, means: [means])] }
            guard !has.isNever else { return [(condition: .always, means: [nil])] }
            
            return [(condition: has, means: [means]), (condition: lacks, means: [nil])]
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// The trip has the means in every history.
    static func sure(_ means: String) -> TripMeans {
        .given(means, has: .always, lacks: .never)
    }
    
    // MARK: - Private
}
