//
//  StageMeaning.swift
//  Akasha
//

/// What a reference to an entity without `stage` means at an instant where it may mean several stages: a stage that
/// holds the instant, or, where none does, the stage the entity out of world time reads there.
enum StageMeaning: Hashable {
    // MARK: - Property
    case held(StageKey)
    case outOfWorld(StageKey)
    
    /// The stage where it holds the instant; `nil` out of world time.
    var held: StageKey? {
        guard case let .held(key) = self else { return nil }
        
        return key
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
