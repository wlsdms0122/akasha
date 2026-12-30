//
//  LinkEliminationCache.swift
//  Akasha
//

/// The links each network of one set of solutions is read without, found once however many distances are read of it.
final class LinkEliminationCache {
    // MARK: - Property
    private var entries: [Int: LinkElimination?] = [:]
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// Those of `network`, the one of the solutions numbered `number`; `nil` where it holds no link.
    func elimination(of network: SettledNetwork, numbered number: Int) -> LinkElimination? {
        if let entry = entries[number] {
            return entry
        }
        
        let entry = network.linkElimination()
        entries[number] = .some(entry)
        
        return entry
    }
    
    // MARK: - Private
}
