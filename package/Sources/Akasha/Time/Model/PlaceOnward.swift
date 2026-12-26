//
//  PlaceOnward.swift
//  Akasha
//

/// What the way up from a mover comes to that may itself lie elsewhere (`PlaceContainment.onward(from:)`).
enum PlaceOnward: Equatable {
    // MARK: - Property
    case loose(String)
    /// A mover that is neither loose nor mortal.
    case mover
    case none
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
