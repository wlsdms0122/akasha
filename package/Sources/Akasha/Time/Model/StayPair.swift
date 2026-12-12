//
//  StayPair.swift
//  Akasha
//

/// Two stays of one stage the `travel` check compares, with the stage's other stays.
struct StayPair {
    // MARK: - Property
    let first: Whereabout
    let second: Whereabout
    /// The stage's stays other than the two.
    let others: [Whereabout]
    
    /// The two stays.
    var stays: (first: Whereabout, second: Whereabout) {
        (first: first, second: second)
    }
    
    // MARK: - Initializer
    init(first: Whereabout, second: Whereabout, others: [Whereabout]) {
        self.first = first
        self.second = second
        self.others = others
    }
    
    // MARK: - Public
    // MARK: - Private
}
