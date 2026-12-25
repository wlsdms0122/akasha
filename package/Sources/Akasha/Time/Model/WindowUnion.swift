//
//  WindowUnion.swift
//  Akasha
//

/// The instants of a time form that are a union of windows, one in each admitted granule of `granularity` (those its
/// filter admits, where it has one), counted from the start of `frame`'s calendar: every one, or those starting
/// from `range`'s `first` node to its `last`, both included. `edges` places each window from its granule's start; the
/// windows' starts and ends never move back as the granule moves on, and each reaches into fewer than `count`
/// admitted granules. `definitions` place the nodes `range` leans on and hold in every placement.
struct WindowUnion {
    // MARK: - Property
    /// Where a window lies in the granule starting at a node.
    enum Edges {
        /// From `from` past the granule's start up to `to` past it, or, where `closing` is given, past the first start
        /// of that unit after it: the granule's end for the granularity's own.
        case part(from: BigInteger, to: BigInteger, closing: GridUnit?)
        /// The first window of a part list of another calendar starting at or after `offset` past the granule's start.
        case cross(PartList, offset: BigInteger)
    }
    
    let definitions: [TimeAtom]
    let granularity: Granularity
    let frame: CalendarFrame
    let count: BigInteger
    let range: (first: Int, last: Int)?
    let edges: Edges
    
    /// Whether the admitted granules have a first, so that none starts before every instant.
    var isBoundedBelow: Bool {
        range != nil
    }
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom],
        granularity: Granularity,
        frame: CalendarFrame,
        count: BigInteger,
        range: (first: Int, last: Int)?,
        edges: Edges
    ) {
        self.definitions = definitions
        self.granularity = granularity
        self.frame = frame
        self.count = count
        self.range = range
        self.edges = edges
    }
    
    // MARK: - Public
    // MARK: - Private
}
