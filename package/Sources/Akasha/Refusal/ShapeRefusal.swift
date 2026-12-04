//
//  ShapeRefusal.swift
//  Akasha
//

struct ShapeRefusal: Error, Equatable {
    // MARK: - Property
    // In the order of AKASHA-1, Refusals, no two equal.
    let reasons: [ShapeReason]
    
    // MARK: - Initializer
    init(reasons: [ShapeReason]) {
        var ordered: [ShapeReason] = []
        for reason in reasons.sorted(by: { $0.precedes($1) }) where ordered.last != reason {
            ordered.append(reason)
        }
        
        self.reasons = ordered
    }
    
    // MARK: - Public
    // MARK: - Private
}
