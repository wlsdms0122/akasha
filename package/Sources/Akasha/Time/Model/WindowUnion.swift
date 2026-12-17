//
//  WindowUnion.swift
//  Akasha
//

/// The instants of a time form that are a union of windows, one in each admitted granule of `granularity` (those its
/// filter admits, where it has one), counted in the calendar whose origin is `origin`: every one, or those starting
/// from `range`'s `first` node to its `last`, both included. `edges` places each window from its granule's start; the
/// windows' starts and ends never move back as the granule moves on, and each reaches into fewer than `count`
/// admitted granules. `definitions` place the nodes `range` leans on and hold in every placement.
struct WindowUnion {
    // MARK: - Property
    /// Where a window lies in the granule starting at a node.
    enum Edges {
        /// From `from` past the granule's start up to `to` past its start, or past its end where `isToFromEnd`.
        case part(from: Int, to: Int, isToFromEnd: Bool)
        /// The first window of a part list of another calendar starting at or after `offset` past the granule's start.
        case cross(PartList, offset: Int)
    }
    
    let definitions: [TimeAtom]
    let granularity: Granularity
    let origin: Int
    let count: Int
    let range: (first: Int, last: Int)?
    let edges: Edges
    
    /// Every granule of the unit, those the filter does not admit as well.
    var carrier: Granularity {
        Granularity(grid: granularity.grid, unit: granularity.unit)
    }
    
    /// Whether the admitted granules have a first, so that none starts before every instant.
    var isBoundedBelow: Bool {
        range != nil
    }
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom],
        granularity: Granularity,
        origin: Int,
        count: Int,
        range: (first: Int, last: Int)?,
        edges: Edges
    ) {
        self.definitions = definitions
        self.granularity = granularity
        self.origin = origin
        self.count = count
        self.range = range
        self.edges = edges
    }
    
    // MARK: - Public
    // MARK: - Private
}
