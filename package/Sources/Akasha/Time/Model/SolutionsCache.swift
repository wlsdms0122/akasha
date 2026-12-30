//
//  SolutionsCache.swift
//  Akasha
//

/// The solutions of one network without some of its choices, by the places of these, each found once.
final class SolutionsCache {
    // MARK: - Property
    private var entries: [Set<Int>: ComponentSolutions] = [:]
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// The solutions without the choices at `places`, as `search` finds them the first time they are asked for.
    func solutions(without places: Set<Int>, searching search: () -> ComponentSolutions) -> ComponentSolutions {
        if let entry = entries[places] {
            return entry
        }
        
        let entry = search()
        entries[places] = entry
        
        return entry
    }
    
    // MARK: - Private
}
