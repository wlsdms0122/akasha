//
//  ChangeKey.swift
//  Akasha
//

/// What an effect starts or stops at the end of its event, its value aside, by which the changes of one event are held
/// to leave each fluent they start holding.
enum ChangeKey: Equatable {
    // MARK: - Property
    /// The key of an `attribute` or `relation` fluent, of which at most one value holds at a time.
    case fluent(FluentKey)
    /// `entity` knowing what a `learns` effect's `of` or `that` gives, one fluent alone.
    case knowing(entity: String, learning: Learning)
    /// `entity` believing `claim`, one fluent alone.
    case believing(entity: String, claim: Proposition)
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
