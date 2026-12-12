//
//  TripContainers.swift
//  Akasha
//

/// The places other than its own that contain the place of each stay of a pair the `travel` check compares: `sure`,
/// those that do in every history, and `maybe`, those that do in some.
struct TripContainers {
    // MARK: - Property
    /// Of the first stay's place.
    let leaving: (sure: Set<String>, maybe: Set<String>)
    /// Of the second stay's place.
    let arriving: (sure: Set<String>, maybe: Set<String>)
    
    // MARK: - Initializer
    init(leaving: (sure: Set<String>, maybe: Set<String>), arriving: (sure: Set<String>, maybe: Set<String>)) {
        self.leaving = leaving
        self.arriving = arriving
    }
    
    // MARK: - Public
    // MARK: - Private
}
