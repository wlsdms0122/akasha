//
//  ChangeKey.swift
//  Akasha
//

/// What an effect starts or stops at the end of its event, its value aside, by which the changes of one event are held
/// to leave each fluent they start holding (AKASHA-5, Fluents).
enum ChangeKey: Equatable {
    // MARK: - Property
    /// The key of an `attribute` or `relation` fluent, of which at most one value holds at a time.
    case fluent(FluentKey)
    /// `entity` knowing what a `learns` effect's `of` or `that` gives (AKASHA-4, Knowledge in one history), one fluent
    /// alone.
    case knowing(entity: String, learning: Learning)
    /// `entity` believing `claim` (AKASHA-2, Claims), one fluent alone.
    case believing(entity: String, claim: Proposition)
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
