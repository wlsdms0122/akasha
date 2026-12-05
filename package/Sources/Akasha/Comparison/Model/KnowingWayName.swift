//
//  KnowingWayName.swift
//  Akasha
//

/// The name of a way of knowing (AKASHA-4, Ways of knowing), in the order of its tables.
enum KnowingWayName: String, CaseIterable {
    // MARK: - Property
    case participant
    case learns
    case tells
    case uses
    case `public`
    
    /// Its place in the order of the tables.
    var rank: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
