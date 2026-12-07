//
//  DistanceCache.swift
//  Akasha
//

/// Each distance read by search over one set of solutions, with the limit the search stopped at, so that each is
/// searched once however often it is read.
final class DistanceCache {
    // MARK: - Property
    private var entries: [[Int]: (range: DistanceRange?, stop: ResourceLimit?)] = [:]
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// The distance from `from` to `to`, as `search` reads it the first time it is asked for.
    func distance(
        from: Int,
        to: Int,
        searching search: () -> (range: DistanceRange?, stop: ResourceLimit?)
    ) -> (range: DistanceRange?, stop: ResourceLimit?) {
        if let entry = entries[[from, to]] {
            return entry
        }
        
        let entry = search()
        entries[[from, to]] = entry
        
        return entry
    }
    
    // MARK: - Private
}
