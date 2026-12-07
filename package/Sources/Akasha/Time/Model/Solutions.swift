//
//  Solutions.swift
//  Akasha
//

/// The solutions of a network, each the network under one choice of children that leaves a placement: every one, or,
/// where the search for them stopped at a resource limit, those it found and networks that hold every solution. Each
/// network that holds a solution bounds it from outside, so a distance is read from the found ones where they already
/// bound it as those networks do, as every solution then bounds it so too.
struct Solutions {
    // MARK: - Property
    /// The solutions found: every one where `cut` is `nil`.
    let found: [DistanceMatrix]
    /// Where the search stopped before visiting every choice: networks each solution lies within, and the limit it
    /// stopped at.
    let cut: (outer: [DistanceMatrix], limit: ResourceLimit)?
    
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
    init(found: [DistanceMatrix], cut: (outer: [DistanceMatrix], limit: ResourceLimit)? = nil) {
        self.found = found
        self.cut = cut
    }
    
    /// The solutions of each, held together.
    init(joining parts: [Solutions]) {
        let found = parts.flatMap(\.found)
        guard let limit = parts.lazy.compactMap(\.cut?.limit).first else {
            self.init(found: found)
            
            return
        }
        
        self.init(found: found, cut: (outer: parts.flatMap { $0.cut?.outer ?? $0.found }, limit: limit))
    }
    
    // MARK: - Public
    /// How far the node `to` lies after the node `from` over every solution; `nil` where none is held. Where the found
    /// ones do not bound it as the outer networks do, it is their bound, and the limit the search stopped at is
    /// recorded.
    func distance(from: Int, to: Int) -> DistanceRange? {
        let inner = Self.joined(found.map { $0.distance(from: from, to: to) })
        guard let cut else { return inner }
        
        let outer = Self.joined(cut.outer.map { $0.distance(from: from, to: to) })
        if inner != outer {
            ResourceLimits.current.record([cut.limit])
        }
        
        return outer
    }
    
    /// The solutions and outer networks each as `transform` gives them, without those it gives none for.
    func compactMap(_ transform: (DistanceMatrix) -> DistanceMatrix?) -> Solutions {
        Solutions(
            found: found.compactMap(transform),
            cut: cut.map { (outer: $0.outer.compactMap(transform), limit: $0.limit) }
        )
    }
    
    // MARK: - Private
    private static func joined(_ ranges: [DistanceRange]) -> DistanceRange? {
        guard let first = ranges.first else { return nil }
        
        return ranges.dropFirst().reduce(first) { $0.joined(with: $1) }
    }
}
