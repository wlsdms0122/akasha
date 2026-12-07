//
//  MatrixChanges.swift
//  Akasha
//

/// The cells a distance matrix changed since it began recording, in ascending order of their index, each with its
/// bound after the change.
struct MatrixChanges {
    // MARK: - Property
    let indices: [Int]
    let bounds: [Bound?]
    
    // MARK: - Initializer
    init(indices: [Int], bounds: [Bound?]) {
        self.indices = indices
        self.bounds = bounds
    }
    
    // MARK: - Public
    // MARK: - Private
}
