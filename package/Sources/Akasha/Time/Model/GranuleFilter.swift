//
//  GranuleFilter.swift
//  Akasha
//

/// The granules of a unit that hold at least `leastChildren` granules of the next unit, or, where `isNegated`, those
/// that hold fewer: the parents in which a partial date's number is there, as a 30th day is only in months of 30 days
/// or more (AKASHA-3, Instants and granules).
struct GranuleFilter: Equatable {
    // MARK: - Property
    let leastChildren: Int
    let isNegated: Bool
    
    var negated: GranuleFilter {
        GranuleFilter(leastChildren: leastChildren, isNegated: !isNegated)
    }
    
    // MARK: - Initializer
    init(leastChildren: Int, isNegated: Bool = false) {
        self.leastChildren = leastChildren
        self.isNegated = isNegated
    }
    
    // MARK: - Public
    func admits(childCount: Int) -> Bool {
        (childCount >= leastChildren) != isNegated
    }
    
    // MARK: - Private
}
