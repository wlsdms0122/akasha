//
//  CalendarFrame.swift
//  Akasha
//

/// A calendar on world time: its granules, and the node of its start, from which they are counted. The reference
/// calendar starts at node 0.
struct CalendarFrame {
    // MARK: - Property
    let grid: CalendarGrid
    let origin: Int
    /// The node its start lies a fixed distance past in every placement, and that distance: node 0 where it starts at
    /// a date of a calendar so placed, as the reference calendar does at 0, and its own start otherwise.
    let root: (node: Int, offset: Int)
    
    // MARK: - Initializer
    init(grid: CalendarGrid, origin: Int, root: (node: Int, offset: Int)? = nil) {
        self.grid = grid
        self.origin = origin
        self.root = root ?? (node: origin, offset: 0)
    }
    
    // MARK: - Public
    // MARK: - Private
}
