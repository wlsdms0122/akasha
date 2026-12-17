//
//  SimplexTrailEntry.swift
//  Akasha
//

/// One change an assertion makes to a general simplex, undone on backtracking.
enum SimplexTrailEntry {
    // MARK: - Property
    /// The lower bound of `variable` was `previous`.
    case lower(variable: Int, previous: AssertedBound?)
    /// The upper bound of `variable` was `previous`.
    case upper(variable: Int, previous: AssertedBound?)
    /// A conflict was found; there was none before.
    case conflict
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}

