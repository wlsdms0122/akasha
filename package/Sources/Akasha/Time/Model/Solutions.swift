//
//  Solutions.swift
//  Akasha
//

/// The solutions of a network, each the network under one choice of children that leaves a placement, as a restriction
/// gives it: every one, or, where the search for them stopped at a resource limit, those it found and networks that
/// hold every solution. A distance the found ones do not bound as those networks do is read by a branch and bound
/// search over the network, which passes over every branch the found ones already cover.
struct Solutions {
    // MARK: - Property
    /// The solutions found: every one where `cut` is `nil`.
    let found: [DistanceMatrix]
    /// Where the search stopped before visiting every choice: networks each solution lies within, the network searched
    /// and the restriction each of its solutions is given, and the limit the search stopped at.
    let cut: (
        outer: [DistanceMatrix],
        network: TimeNetwork,
        restriction: SolutionRestriction,
        limit: ResourceLimit
    )?
    
    private let cache = DistanceCache()
    
    /// Whether no solution is held: none found where every one is, or none within the outer networks.
    var isEmpty: Bool {
        (cut?.outer ?? found).isEmpty
    }
    
    /// Networks whose distances together hold every solution's: the solutions where every one is found, or else the
    /// outer networks, the limit the search stopped at recorded.
    var bounding: [DistanceMatrix] {
        guard let cut else { return found }
        
        ResourceLimits.current.record([cut.limit])
        
        return cut.outer
    }
    
    // MARK: - Initializer
    init(
        found: [DistanceMatrix],
        cut: (
            outer: [DistanceMatrix],
            network: TimeNetwork,
            restriction: SolutionRestriction,
            limit: ResourceLimit
        )? = nil
    ) {
        self.found = found
        self.cut = cut
    }
    
    // MARK: - Public
    /// How far the node `to` lies after the node `from` over every solution; `nil` where none is held. Where the found
    /// ones do not bound it as the outer networks do and the search for the rest stops, it is the outer networks'
    /// bound, and the limit that search stopped at is recorded.
    func distance(from: Int, to: Int) -> DistanceRange? {
        let inner = Self.joined(found.map { $0.distance(from: from, to: to) })
        guard let cut else { return inner }
        
        let outer = Self.joined(cut.outer.map { $0.distance(from: from, to: to) })
        guard inner != outer else { return inner }
        
        let searched = cache.distance(from: from, to: to) {
            cut.network.distance(from: from, to: to, restricted: cut.restriction, joining: inner)
        }
        guard let stop = searched.stop else { return searched.range }
        
        ResourceLimits.current.record([stop])
        
        return outer
    }
    
    /// The solutions, and the outer networks, each under the restriction too.
    func holding(_ restriction: SolutionRestriction) -> Solutions {
        Solutions(
            found: found.flatMap(restriction.restricting),
            cut: cut.map { cut in
                (
                    outer: cut.outer.flatMap(restriction.restricting),
                    network: cut.network,
                    restriction: cut.restriction.adding(restriction),
                    limit: cut.limit
                )
            }
        )
    }
    
    // MARK: - Private
    private static func joined(_ ranges: [DistanceRange]) -> DistanceRange? {
        guard let first = ranges.first else { return nil }
        
        return ranges.dropFirst().reduce(first) { $0.joined(with: $1) }
    }
}
