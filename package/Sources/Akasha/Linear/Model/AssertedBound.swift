//
//  AssertedBound.swift
//  Akasha
//

/// A lower or upper bound asserted on a variable of a general simplex, with the identifier its caller gave it.
struct AssertedBound: Equatable {
    // MARK: - Property
    let value: DeltaRational
    let identifier: Int
    
    // MARK: - Initializer
    init(value: DeltaRational, identifier: Int) {
        self.value = value
        self.identifier = identifier
    }
    
    // MARK: - Public
    // MARK: - Private
}

