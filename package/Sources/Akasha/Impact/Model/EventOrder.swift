//
//  EventOrder.swift
//  Akasha
//

/// The order of two events, *a* and *b*, over the histories the records allow (AKASHA-1, Acceptance).
enum EventOrder: String, Equatable, Sendable {
    // MARK: - Property
    /// *a* ends no later than *b* starts in every history.
    case before
    /// *b* ends no later than *a* starts in every history.
    case after
    /// Neither.
    case open
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
