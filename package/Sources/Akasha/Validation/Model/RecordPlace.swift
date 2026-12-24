//
//  RecordPlace.swift
//  Akasha
//

/// Where a record held to its form is, which is where a reason about it points.
enum RecordPlace: Equatable {
    // MARK: - Property
    /// In the copy, by its id.
    case copy(id: String)
    /// In the `put` at the index in `ops`, of a record without an `id` that is a string, which the copy cannot hold.
    case operation(Int)
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
